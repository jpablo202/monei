# monei-infra — Terraform AWS

Infraestructura de Monei en AWS, mapeada desde el diagrama original con Monei Cloud Account + Proveedor Mbanq.

## Arquitectura

```
Mobile Apps → CloudFront + WAF → ALB → ECS Fargate (API Server) → RDS PostgreSQL
                                                          ↓
Oficina A → VPN Túnel ─┐                         NAT Gateway A (EIP a) → Mbanq API
Oficina B → VPN Túnel ─┴→ Transit Gateway →
                                                  NAT Gateway B (EIP b) → Mbanq Backoffice
```

### Componentes AWS

| Componente original | Servicio AWS |
|---|---|
| F Door | CloudFront + WAF |
| API Server | ECS Fargate + ALB |
| Monei DB | RDS PostgreSQL Multi-AZ |
| Tunel VPN | AWS Site-to-Site VPN |
| VPN client | Transit Gateway |
| Gateway A / IP a | NAT Gateway A + Elastic IP |
| Gateway B / IP b | NAT Gateway B + Elastic IP |

## Estructura

```
monei-infra/
├── modules/
│   ├── vpc/          → VPC, subredes, route tables, flow logs
│   ├── gateways/     → NAT Gateway A y B, Elastic IPs, rutas a Mbanq
│   ├── vpn/          → Transit Gateway, Customer Gateways, Site-to-Site VPN
│   ├── rds/          → RDS PostgreSQL, Secrets Manager, subnet group
│   ├── ecs/          → ECS Fargate, ALB, ECR, autoscaling
│   └── cloudfront/   → CloudFront, WAF, S3 logs
└── environments/
    └── prod/
        ├── main.tf
        ├── variables.tf
        ├── outputs.tf
        └── terraform.tfvars.example
```

## Primeros pasos

### 1. Pre-requisitos

```bash
# Instalar Terraform >= 1.6
terraform -version

# Configurar credenciales AWS
aws configure
# o via variables de entorno:
# export AWS_ACCESS_KEY_ID=...
# export AWS_SECRET_ACCESS_KEY=...
# export AWS_DEFAULT_REGION=us-east-1
```

### 2. Certificado ACM

El certificado para `api.monei.com` debe estar en `us-east-1` (requerido por CloudFront):

```bash
aws acm request-certificate \
  --domain-name api.monei.com \
  --validation-method DNS \
  --region us-east-1
```

Copia el ARN resultante en `terraform.tfvars`.

### 3. Variables

```bash
cd environments/prod
cp terraform.tfvars.example terraform.tfvars
# Editar terraform.tfvars con valores reales
```

Variables obligatorias a cambiar:
- `office_a_ip` / `office_b_ip` — IPs públicas reales de los routers
- `mbanq_api_cidr` / `mbanq_backoffice_cidr` — CIDRs reales de Mbanq
- `api_image` — URI de tu imagen en ECR
- `api_domain` — dominio real del API
- `certificate_arn` — ARN del certificado ACM

### 4. Deploy

```bash
cd environments/prod
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

### 5. Post-deploy: configurar routers de las oficinas

Tras el apply, obtén las IPs de los túneles VPN:

```bash
terraform output vpn_tunnel_a1_address  # IP túnel 1 para Oficina A
terraform output vpn_tunnel_b1_address  # IP túnel 1 para Oficina B
```

Configura el router de cada oficina con:
- **Remote endpoint**: la IP del túnel output
- **Pre-shared key**: disponible en la consola AWS → VPN → Download Configuration
- **Local CIDR**: LAN de la oficina (`192.168.x.0/24`)
- **Remote CIDR**: VPC CIDR (`10.0.0.0/16`)

### 6. Whitelist en Mbanq

Proporciona estas IPs a Mbanq para whitelistear:

```bash
terraform output elastic_ip_a  # → whitelist para API de Mbanq
terraform output elastic_ip_b  # → whitelist para Backoffice Mbanq
```

### 7. DNS

Apunta tu dominio `api.monei.com` al dominio CloudFront:

```bash
terraform output cloudfront_domain
# → xxxxxxxx.cloudfront.net
# Crear CNAME: api.monei.com → xxxxxxxx.cloudfront.net
```

## Seguridad implementada

- **RDS**: solo accesible desde el SG de ECS, Multi-AZ, encrypted at rest, backups 7 días
- **ECS**: sin IP pública, tráfico de entrada solo desde ALB
- **ALB**: solo acepta tráfico del prefix list administrado de CloudFront
- **CloudFront**: header secreto `X-CloudFront-Secret` para evitar bypass del ALB
- **WAF**: Core Rule Set + rate limiting 500 req/5min + IP Reputation List
- **NAT Gateways**: IPs estáticas para whitelist en Mbanq
- **VPN**: IKEv1/IKEv2, cifrado AES-256
- **VPC Flow Logs**: habilitados, 30 días retención
- **Secrets Manager**: contraseña RDS generada aleatoriamente, 32 chars

## Costos aproximados (us-east-1, 24/7)

| Servicio | Costo mensual aprox |
|---|---|
| NAT Gateway x2 | ~$65 |
| Transit Gateway | ~$36 + tráfico |
| VPN x2 | ~$72 |
| ECS Fargate (0.5vCPU, 1GB x2) | ~$30 |
| RDS db.t3.medium Multi-AZ | ~$100 |
| CloudFront + WAF | variable (tráfico) |
| **Total base** | **~$300/mes** |

> Para reducir costos en dev/staging: usar Single-AZ en RDS, un solo NAT Gateway,
> y sin Transit Gateway (reemplazar por VGW si solo hay 2 oficinas).
