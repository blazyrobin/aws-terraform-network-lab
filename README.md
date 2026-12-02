# AWS Terraform Network Lab

Laboratorio de infraestructura como código con **Terraform** en **AWS (us-east-1)**: una red segmentada en capas pública y privada, con cómputo, almacenamiento y acceso administrativo sin SSH.

El proyecto aplica conceptos de redes (segmentación, ruteo, control de acceso por capas) sobre servicios de nube, con costo mínimo y sin NAT Gateway.

## Arquitectura

```mermaid
flowchart TB
    Internet((Internet))
    Admin([Administrador])
    SSM[AWS Systems Manager<br/>Session Manager]

    subgraph VPC["VPC 10.0.0.0/16 - us-east-1"]
        IGW[Internet Gateway]

        subgraph PUB["Subnet publica 10.0.1.0/24 (AZ a)<br/>Route table: 0.0.0.0/0 -> IGW"]
            WEB["EC2 web<br/>Apache :80<br/>SG: web-sg"]
        end

        subgraph PRIV["Subnet privada 10.0.11.0/24 (AZ a)<br/>Route table: solo ruta local + endpoint S3"]
            BACK["EC2 backend<br/>Sin IP publica<br/>SG: backend-sg"]
        end

        EP[/"Gateway Endpoint S3"/]
    end

    S3[("Bucket S3<br/>cifrado, sin acceso publico")]

    Internet -->|HTTP 80| IGW --> WEB
    WEB -->|HTTP 80, solo desde web-sg| BACK
    BACK -->|HTTPS 443| EP --> S3
    Admin -->|Sesion IAM, sin puerto 22| SSM -.-> WEB
```

Además de las subnets mostradas, el diseño incluye una segunda subnet pública (`10.0.2.0/24`) y una segunda privada (`10.0.12.0/24`) en otra Availability Zone, listas para ampliar el laboratorio.

## Recursos desplegados (29)

| Capa | Recursos |
|---|---|
| Red | VPC, 2 subnets públicas, 2 privadas, Internet Gateway, 2 route tables, 4 asociaciones, Gateway Endpoint de S3 |
| Seguridad | 2 Security Groups con 4 reglas (una basada en referencia a otro SG) |
| IAM | Rol de EC2, adjunto de `AmazonSSMManagedInstanceCore`, instance profile, política de S3 con mínimo privilegio |
| Cómputo | EC2 pública (Apache) y EC2 privada (servidor Python), Amazon Linux 2023, IMDSv2 obligatorio, discos gp3 cifrados |
| Almacenamiento | Bucket S3 con bloqueo de acceso público, cifrado SSE-S3 y versionado |

## Plan de direccionamiento

| Segmento | CIDR | Salida |
|---|---|---|
| VPC | 10.0.0.0/16 | - |
| Pública 1 / 2 | 10.0.1.0/24 / 10.0.2.0/24 | Internet Gateway |
| Privada 1 / 2 | 10.0.11.0/24 / 10.0.12.0/24 | Solo endpoint de S3 |

## Decisiones de diseño

- **Subnet pública vs privada:** la diferencia es la route table (`0.0.0.0/0 -> IGW`), no el nombre.
- **Security Groups encadenados:** `backend-sg` solo acepta el puerto 80 con origen `web-sg` (regla por identidad, no por IP).
- **SSM en lugar de SSH:** no se abre el puerto 22 ni se manejan llaves; el acceso queda auditado en CloudTrail.
- **Sin NAT Gateway:** ahorra ~32 USD/mes. La subnet privada llega a S3 mediante un Gateway Endpoint (gratuito).
- **IMDSv2 obligatorio y discos cifrados:** buenas prácticas de seguridad por defecto.
- **Dependencias explícitas:** `depends_on` en el backend para garantizar que la ruta a S3 y los permisos existan antes de que corra el `user_data`.

## Requisitos

- Terraform >= 1.5
- AWS CLI configurado con credenciales de un usuario IAM (nunca root)
- Cuenta de AWS (el laboratorio está pensado para costar centavos si se destruye al terminar)

## Uso

```bash
git clone https://github.com/blazyrobin/aws-terraform-network-lab.git
cd aws-terraform-network-lab
cp terraform.tfvars.example terraform.tfvars   # en Windows: Copy-Item
terraform init
terraform plan
terraform apply
```

Para limpiar todo:

```bash
terraform destroy
```

## Pruebas de validación

| Prueba | Qué demuestra |
|---|---|
| `curl` a la IP pública de la web | Internet Gateway, ruteo y SG públicos funcionan |
| `curl` al backend desde la web (vía SSM) | El SG privado acepta tráfico solo desde la capa web |
| Archivo en `s3://<bucket>/proof/` subido por el backend | El Gateway Endpoint funciona sin salida a internet |

### Evidencias

![Web pública](docs/images/01-web-publica.png)
![Backend privado](docs/images/02-backend-privado.png)
![Prueba del endpoint S3](docs/images/03-s3-endpoint.png)
![Resource map de la VPC](docs/images/05-resource-map.png)
![Resource map de la VPC](docs/images/06-resource-map.png)


## Estructura del proyecto

```
.
├── versions.tf    # Versiones de Terraform y provider
├── providers.tf   # Provider AWS y default_tags
├── variables.tf   # Variables de entrada
├── locals.tf      # Valores calculados
├── network.tf     # VPC, subnets, IGW, route tables, endpoint S3
├── security.tf    # Security Groups y reglas
├── iam.tf         # Rol, políticas e instance profile
├── compute.tf     # Instancias EC2
├── storage.tf     # Bucket S3
└── outputs.tf     # Valores de salida
```

## Mejoras futuras

- Refactorizar a módulos reutilizables (`network`, `compute`, `security`).
- Backend remoto con S3 y bloqueo de estado.
- Interface Endpoints de SSM para administrar la instancia privada directamente.
- NACLs como capa adicional de control.
- NAT Gateway para entornos que requieran salida a internet desde la capa privada.
- Pipeline de CI con `terraform fmt`, `validate` y `tflint`.

## Costos

Diseñado para costo mínimo: sin NAT Gateway ni Interface Endpoints. Se recomienda ejecutar `terraform destroy` al terminar cada sesión.