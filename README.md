# k8s-gitops-platform

Plataforma Kubernetes local gestionada con GitOps. Un cluster kind se levanta con Terraform; desde ahí, Argo CD sincroniza todo lo demás desde este repositorio, y Argo Rollouts despliega cada versión nueva como canary.

> **Estado:** en construcción. Por ahora el repositorio tiene la estructura; la infraestructura y los servicios se agregan por etapas (ver [Hoja de ruta](#hoja-de-ruta)).

## Stack

| Capa | Herramienta |
| --- | --- |
| Cluster local | [kind](https://kind.sigs.k8s.io/) sobre Docker |
| Infraestructura como código | [Terraform](https://www.terraform.io/) ≥ 1.10 |
| Red, Gateway API y observabilidad de red | [Cilium](https://cilium.io/) + [Hubble](https://github.com/cilium/hubble) |
| GitOps | [Argo CD](https://argo-cd.readthedocs.io/) (patrón app-of-apps) |
| Despliegue progresivo | [Argo Rollouts](https://argoproj.github.io/rollouts/) (canary) |
| Secretos en Git | [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) (`kubeseal`) |
| Firma de imágenes | [cosign](https://github.com/sigstore/cosign) |
| CI/CD | GitHub Actions |
| Servicios | Backend en Go · frontend HTML estático sobre nginx sin privilegios |

## Cómo funciona

```mermaid
flowchart LR
    dev[Push / PR] --> ci[ci.yaml<br/>PR]
    dev --> rel[release.yaml<br/>main]
    rel -->|build, firma con cosign| img[(Imagen)]
    rel -->|commit con el digest nuevo| repo[(Este repo<br/>deploy/)]
    tf[Terraform<br/>infra/] -->|cluster, Cilium,<br/>Argo CD, app raíz| k8s[Cluster kind]
    repo -->|sincroniza| argo[Argo CD]
    argo --> k8s
    k8s --> ro[Argo Rollouts<br/>canary]
```

1. **Terraform instala solo lo necesario para arrancar:** el cluster kind, Cilium, Argo CD y la app raíz. Todo lo demás entra por un commit.
2. **La app raíz** apunta a `platform/apps/`, donde hay una `Application` de Argo CD por componente.
3. **En cada merge a `main`**, `release.yaml` construye la imagen, la firma con cosign y escribe su digest en `deploy/`. Como código, infraestructura y estado deseado viven en el mismo repositorio, el pipeline no necesita credenciales extra para eso.
4. **Argo CD detecta el cambio** y Argo Rollouts lo despliega como canary.

## Estructura del repositorio

```
.
├── Makefile
├── versions.md              # versiones fijadas de herramientas y componentes
├── infra/                   # Terraform: cluster, Cilium, Argo CD, app raíz
├── platform/
│   ├── apps/                # una Application de Argo CD por componente
│   └── manifests/           # configuración propia: gateway, issuers, políticas, secretos sellados
├── services/
│   ├── backend/             # Go
│   └── frontend/            # HTML estático sobre nginx sin privilegios
├── deploy/
│   ├── base/                # Rollout, Services, HTTPRoutes, PodMonitor
│   └── overlays/
│       ├── staging/
│       └── prod/
└── .github/workflows/       # ci.yaml (PR) y release.yaml (main)
```

## Requisitos

| Herramienta | Para qué | Versión probada |
| --- | --- | --- |
| Docker Desktop, Colima u OrbStack | Corre los nodos de kind (asignar **8 GB de RAM y 4 CPU**) | Docker 29.9 |
| kind | Crea el cluster en contenedores | 0.33 |
| terraform ≥ 1.10 | Crea el cluster e instala Cilium y Argo CD | 1.17 |
| kubectl | Operar e inspeccionar | 1.36 |
| helm | Operar e inspeccionar | 4.3 |
| cilium CLI, hubble CLI | Estado de Cilium y flujos de red | 0.20 / 1.20 |
| kubectl-argo-rollouts | Ver y operar los canary | 1.11 |
| kubeseal | Cifrar secretos para Git | 0.41 |
| cosign | Verificar firmas a mano | 3.1 |
| gh | Crear el repo y revisar workflows | 2.102 |

> En Windows con Docker Desktop sobre WSL2, WSL toma por defecto la mitad de la RAM del equipo. Para llegar a 8 GB, sube el límite en `%USERPROFILE%\.wslconfig` (por ejemplo `memory=10GB`) y reinicia con `wsl --shutdown`.

## Limitaciones conocidas

**`cilium connectivity test` da 81/82 en Docker Desktop sobre WSL2.** Todas las pruebas de red pasan; falla solo `check-log-errors`, porque cada agente de Cilium registra una vez:

```
Forcefully terminating sockets connected to deleted service backends not supported by underlying kernel
... kernel CONFIG_INET_DIAG_DESTROY must be set
```

Los nodos de kind usan el kernel del host, y el kernel de WSL2 (6.6.87.1) no trae `CONFIG_INET_DIAG_DESTROY`. El efecto es que, al retirarse un pod de un Service, las conexiones abiertas hacia él se cierran por timeout en vez de al instante; el tráfico normal no se ve afectado. Desactivar `socketLB.terminatePodConnections` no evita el mensaje en Cilium 1.20.5. Se arregla usando un kernel de WSL2 compilado con esa opción (`kernel=` en `.wslconfig`); en Linux nativo el test debería pasar completo.

## Hoja de ruta

- [x] Herramientas instaladas y estructura del repositorio
- [ ] `infra/`: cluster kind, Cilium, Argo CD y app raíz con Terraform
- [ ] `platform/`: componentes de plataforma gestionados por Argo CD
- [ ] `services/`: backend en Go y frontend estático
- [ ] `deploy/`: Rollouts canary con overlays de staging y prod
- [ ] `.github/workflows/`: CI en PR y release con firma y actualización de digest
- [ ] `Makefile` con atajos para levantar y bajar el lab
