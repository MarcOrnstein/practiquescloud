# Pràctica 1.5 (Pt1.5) — VPC amb subxarxes públiques i privades, EC2 i S3 amb Terraform

| | |
|---|---|
| **Alumne** | Marc Hernandez Dominguez |
| **Mòdul** | Cloud Computing (ASIX2) |
| **Repositori** | [practiquescloud](https://github.com/MarcOrnstein/practiquescloud) |
| **Tecnologia** | Terraform + AWS |
| **Regió** | `var.region` (per defecte `us-east-1`) |
| **Carpeta** | `pt-1-5/` |

---

## 1. Objectiu

Desplegar amb **Terraform** una infraestructura completa a AWS aplicant els conceptes
d'**Infraestructura com a Codi (IaC)**:

- Una **VPC** amb CIDR parametritzat (`10.0.0.0/16` per defecte).
- **2 subxarxes públiques** i **2 subxarxes privades** generades dinàmicament amb
  `count`/`for_each` a partir de `var.subnet_count`.
- Un **Internet Gateway** i una **taula de rutes pública** associada a les subxarxes
  públiques, més una taula de rutes privada.
- Un **Security Group** amb:
  - HTTP (port 80) des de qualsevol IP.
  - SSH (port 22) només des de `var.my_ip`.
  - ICMP només des de l'interior de la VPC (`var.vpc_cidr`).
  - Egress total (`-1`) cap a qualsevol IP.
- **Instàncies EC2 públiques i privades** amb `count`, distribuïdes a les seves
  subxarxes. Només les públiques reben IP pública.
- Un **bucket S3 condicional** (`var.create_s3_bucket`).
- **Outputs** amb IDs, IPs públiques i privades i el nom del bucket.

---

## 2. Arquitectura

```mermaid
flowchart TB
    Internet((Internet))

    subgraph VPC["VPC (var.vpc_cidr)"]
        IGW[Internet Gateway]
        RTpub[Taula de rutes pública]
        RTpriv[Taula de rutes privada]

        subgraph PUB["Subxarxes públiques (var.subnet_count)"]
            PubSub1[Public Subnet 1]
            PubSub2[Public Subnet 2]
            PubEC2[Instàncies EC2 públiques]
        end

        subgraph PRIV["Subxarxes privades (var.subnet_count)"]
            PrivSub1[Private Subnet 1]
            PrivSub2[Private Subnet 2]
            PrivEC2[Instàncies EC2 privades]
        end

        SG[Security Group]
    end

    S3[(Bucket S3 condicional)]

    Internet <--> IGW
    IGW --> RTpub
    RTpub --> PubSub1
    RTpub --> PubSub2
    RTpriv --> PrivSub1
    RTpriv --> PrivSub2
    PubSub1 --> PubEC2
    PubSub2 --> PubEC2
    PrivSub1 --> PrivEC2
    PrivSub2 --> PrivEC2
    SG -.-> PubEC2
    SG -.-> PrivEC2
```

### Resum de xarxes (valors per defecte)

| Recurs | CIDR | Tipus |
|---|---|---|
| VPC | `10.0.0.0/16` | — |
| Subxarxa pública 1 | `10.0.0.0/24` | pública |
| Subxarxa pública 2 | `10.0.1.0/24` | pública |
| Subxarxa privada 1 | `10.0.2.0/24` | privada |
| Subxarxa privada 2 | `10.0.3.0/24` | privada |

Els CIDRs es calculen amb `cidrsubnet()` evitant solapaments encara que canviï
`var.subnet_count`.

---

## 3. Estructura de fitxers

```text
pt-1-5/
├── assets/              # Diagrames i captures (opcional)
├── main.tf              # VPC, subxarxes, IGW, rutes, SG, EC2 i S3
├── variables.tf         # Les 9 variables de la pràctica
├── outputs.tf           # IDs, IPs i nom del bucket S3
├── provider.tf          # Terraform + provider AWS amb var.region
├── README.md            # Aquesta documentació
└── .gitignore           # Exclou state, .terraform/ i claus .pem
```

---

## 4. Variables (`variables.tf`)

| Variable | Tipus | Per defecte | Descripció |
|---|---|---|---|
| `region` | `string` | `us-east-1` | Regió d'AWS |
| `project_name` | `string` | `practiquescloud` | Nom del projecte (tags i S3) |
| `instance_count` | `number` | `1` | Instàncies per subxarxa |
| `subnet_count` | `number` | `2` | Subxarxes per tipus (públiques i privades) |
| `instance_type` | `string` | `t3.micro` | Tipus d'instància |
| `instance_ami` | `string` | `ami-04b938437b69a2c9c` | AMI d'Amazon Linux 2023 |
| `create_s3_bucket` | `bool` | `true` | Crea el bucket S3 o no |
| `vpc_cidr` | `string` | `10.0.0.0/16` | CIDR de la VPC |
| `my_ip` | `string` | `0.0.0.0/0` | CIDR permès per SSH |

> Per limitar SSH a la teva IP: `terraform apply -var="my_ip=LA_TEVA_IP/32"`.

---

## 5. Requisits previs

1. **Terraform** instal·lat (versió `>= 1.5`):

   ```bash
   terraform version
   ```

2. **AWS CLI** configurada amb credencials vàlides:

   ```bash
   aws configure
   aws sts get-caller-identity
   ```

3. Permisos per crear VPC, subxarxes, Security Groups, instàncies EC2 i S3.

> ⚠️ Les credencials d'AWS **no** s'han de pujar mai al repositori.

---

## 6. Desplegament

Totes les comandes s'executen des de la carpeta `pt-1-5/`:

```bash
cd pt-1-5
```

### Pas 1 — Inicialitzar el projecte

```bash
terraform init
```

### Pas 2 — Formatar i validar

```bash
terraform fmt
terraform validate
```

### Pas 3 — Revisar el pla

```bash
terraform plan
```

### Pas 4 — Aplicar la configuració

```bash
terraform apply
```

Cal confirmar amb `yes` (o `terraform apply -auto-approve`).

### Pas 5 — Consultar les sortides

```bash
terraform output
terraform output instance_ids
terraform output instance_public_ips
terraform output instance_private_ips
terraform output s3_bucket_name
```

---

## 7. Bucket S3 condicional

El bucket només es crea si `create_s3_bucket = true` gràcies a:

```hcl
count = var.create_s3_bucket ? 1 : 0
```

Per desactivar-lo:

```bash
terraform apply -var="create_s3_bucket=false"
```

En aquest cas l'output `s3_bucket_name` retorna `null` (no provoca cap error).

---

## 8. Verificació del desplegament

### 8.1. Connectar-se per SSH a una instància pública

```bash
ssh -i vockey.pem ec2-user@<IP_PÚBLICA>
```

### 8.2. Comprovar el ping intern

Des d'una instància pública, fer ping a la IP privada d'una altra instància dins
la VPC. Ha de funcionar perquè la regla ICMP permet `var.vpc_cidr`.

### 8.3. Comprovar els recursos amb AWS CLI

```bash
aws ec2 describe-instances \
  --region us-east-1 \
  --filters "Name=vpc-id,Equals=$(terraform output -raw vpc_id 2>/dev/null || true)" \
  --query "Reservations[].Instances[].{ID:InstanceId,Name:Tags[?Key=='Name']|[0].Value,Subnet:SubnetId,IP:PublicIpAddress,Type:InstanceType,State:State.Name}" \
  --output table
```

---

## 9. Neteja de recursos

Quan s'acabi la pràctica, **cal eliminar tots els recursos** per evitar costos:

```bash
terraform destroy
```

O sense confirmació:

```bash
terraform destroy -auto-approve
```

> **Nota per a AWS Academy:** la SCP del laboratori denega
> `s3:GetBucketObjectLockConfiguration`. Això fa que el recurs `aws_s3_bucket` es
> creï correctament però que el `refresh` posterior falli amb `AccessDenied`. La
> configuració de la pràctica és correcta; en aquest entorn restringit cal afegir
> `-refresh=false` a `plan`/`apply`/`destroy`, per exemple:
>
> ```bash
> terraform apply -refresh=false
> terraform destroy -refresh=false
> ```
>
> En un compte d'AWS sense aquesta restricció no cal aquest paràmetre.

---

## 10. Resum de recursos creats

| Recurs Terraform | Descripció |
|---|---|
| `aws_vpc.main` | VPC amb `var.vpc_cidr` |
| `aws_subnet.public` | `var.subnet_count` subxarxes públiques |
| `aws_subnet.private` | `var.subnet_count` subxarxes privades |
| `aws_internet_gateway.main` | Internet Gateway de la VPC |
| `aws_route_table.public` | Ruta `0.0.0.0/0` cap a l'IGW |
| `aws_route_table_association.public` | Associació amb les subxarxes públiques |
| `aws_route_table.private` | Taula de rutes privada |
| `aws_route_table_association.private` | Associació amb les subxarxes privades |
| `aws_security_group.main` | HTTP, SSH, ICMP intern i egress total |
| `aws_instance.public` | `instance_count * subnet_count` instàncies públiques |
| `aws_instance.private` | `instance_count * subnet_count` instàncies privades |
| `aws_s3_bucket.main` | Bucket S3 condicional |

**Outputs:** `public_instance_ids`, `private_instance_ids`,
`public_instance_public_ips`, `public_instance_private_ips`,
`private_instance_private_ips`, `instance_ids`, `instance_public_ips`,
`instance_private_ips` i `s3_bucket_name`.

---

## 11. Consideracions de seguretat

- Obrir SSH a `0.0.0.0/0` és acceptable només per a pràctiques. En producció es
  limitaria a la IP de l'administrador (`var.my_ip`) o s'utilitzaria AWS SSM.
- L'estat de Terraform (`terraform.tfstate`) pot contenir informació sensible.
  En entorns reals es recomana un **backend remot** (S3 + DynamoDB).
- El bucket S3 té el **bloqueig d'accés públic** activat.

---

**Autor: Marc Hernandez Dominguez — ASIX2, Cloud Computing.**
