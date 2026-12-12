# Pràctica 1.6 — Arquitectura de xarxa segura a AWS amb Terraform

Desplegament d'una **VPC segura, escalable i multi-AZ** a AWS amb **Terraform**.
La infraestructura inclou un **Bastion Host** amb IP Elàstica, **N instàncies
privades** escalables, **NAT Gateway**, **Security Groups aïllats**, generació
dinàmica de **1 + N claus SSH** i un **bucket S3 privat** amb les claus públiques.

L'accés a les instàncies privades es fa de forma transparent amb **ProxyJump**:
el client SSH local obre el túnel a través del bastió, però les claus privades
de les instàncies **no s'emmagatzemen mai al bastió**.

![Arquitectura de la pràctica pt-1-6](assets/arquitectura.svg)

> El diagrama mostra **3 subxarxes privades** com a exemple de l'escalabilitat
> (`private_instance_count = 3`, provat a la verificació). El valor per defecte
> de la pràctica és **2**, i el nombre es pot canviar amb la variable.

---

## 🏛️ Arquitectura

| Component | Detall |
|---|---|
| **VPC** | `10.0.0.0/16`, DNS support i DNS hostnames activats |
| **Subxarxa pública** | `10.0.1.0/24` a `us-east-1a` — bastió i NAT Gateway |
| **Subxarxes privades** | `N = var.private_instance_count` (per defecte 2). CIDR dinàmic amb `cidrsubnet()`: `10.0.2.0/24`, `10.0.3.0/24`, … |
| **Multi-AZ** | Les subxarxes privades roten entre les AZs amb `element(local.azs, count.index % length(local.azs))` |
| **Internet Gateway** | Taula de rutes pública `0.0.0.0/0 → IGW` |
| **NAT Gateway** | **Un sol NAT Gateway** a la subxarxa pública amb la seva pròpia EIP. Taula de rutes privada `0.0.0.0/0 → NAT` |
| **Bastion Host** | 1 × `t3.micro` a la subxarxa pública + **IP Elàstica fixa** (`aws_eip` + `aws_eip_association`) |
| **Instàncies privades** | `N × t3.micro`, cadascuna a la seva subxarxa privada, **sense IP pública** i amb clau individual |
| **Bastion SG** | Ingress SSH 22 només des de `var.allowed_ip`; egress SSH 22 cap a les subxarxes privades |
| **Private SG** | Ingress SSH 22 només des del Bastion SG i des de si mateix (`self = true`); sense accés directe des d'Internet |
| **Claus SSH** | `tls_private_key` + `aws_key_pair` + `local_file` amb `file_permission = "0400"` (1 bastió + N privades) |
| **S3** | Bucket privat, `aws_s3_bucket_public_access_block`, `aws_s3_bucket_ownership_controls` i les 1 + N claus `.pub` amb `aws_s3_object` |
| **Config SSH** | `templatefile()` + bucle dinàmic → `ssh_config_per_connectar.txt` amb `ProxyJump bastion` |

### Flux de connexió

```text
Màquina local                 Internet                VPC 10.0.0.0/16
─────────────                 ────────                ─────────────────────────────
ssh private-1  ──SSH 22──▶  Bastion Host  ──túnel──▶  private-1 (10.0.2.31)
~/.ssh/private-1.pem         13.219.62.135            private-2 (10.0.3.190)
~/.ssh/bastion.pem           (EIP fixa)               private-N (10.0.4.x …)
                              │
                              └── NAT Gateway ──▶ Internet (només sortida)
```

---

## 📁 Estructura del projecte

```text
exercicis/pt-1-6/
├── assets/
│   ├── arquitectura.svg              # Diagrama de l'arquitectura
│   ├── verificacio-proxyjump.svg     # Captura de la verificació SSH
│   ├── verificacio-ssh.txt           # Sortida real de les connexions SSH
│   └── verificacio-aws.txt           # Sortida real d'EC2, rutes i S3
├── .gitignore                        # Protegeix .pem, .pub, tfstate i config SSH
├── main.tf                           # VPC, subxarxes, EC2, SGs, claus, S3, SSH
├── variables.tf                      # Variables tipades i documentades
├── outputs.tf                        # EIP del bastió, IPs privades, S3…
├── provider.tf                       # Terraform + proveïdors AWS, tls, local, random
├── ssh_config.tpl                    # Plantilla dinàmica de ~/.ssh/config
├── setup_ssh.sh                      # Automatització local idempotent
└── README.md
```

---

## ✅ Requisits

- **Terraform** ≥ 1.5
- **AWS CLI** configurat amb credencials vàlides (`aws sts get-caller-identity`)
- **OpenSSH** al client local
- Permisos per crear VPC, EC2, EIP, NAT Gateway, S3 i CloudFormation

---

## ⚙️ Variables principals

| Variable | Tipus | Per defecte | Descripció |
|---|---|---|---|
| `region` | `string` | `us-east-1` | Regió d'AWS |
| `project_name` | `string` | `practiquescloud` | Prefix de noms i tags |
| `private_instance_count` | `number` | `2` | **Nombre d'instàncies i subxarxes privades** (1–10) |
| `instance_type` | `string` | `t3.micro` | Tipus d'instància |
| `ssh_user` | `string` | `ubuntu` | Usuari de l'AMI Ubuntu |
| `vpc_cidr` | `string` | `10.0.0.0/16` | CIDR de la VPC |
| `public_subnet_cidr` | `string` | `10.0.1.0/24` | CIDR de la subxarxa pública |
| `allowed_ip` | `string` | `77.224.213.247/32` | **La teva IP pública** permesa per SSH al bastió |
| `private_subnet_base_index` | `number` | `2` | Índex inicial de `cidrsubnet()` |

> ⚠️ **Important:** canvia `allowed_ip` per la teva IP pública abans de desplegar:
>
> ```bash
> terraform apply -var="allowed_ip=$(curl -s https://checkip.amazonaws.com)/32"
> ```
>
> Si no ho fas, el Security Group del bastió només acceptarà SSH des de la IP
> indicada a `variables.tf`.

---

## 🚀 Desplegament

```bash
cd exercicis/pt-1-6

# 1. Inicialitza els proveïdors
terraform init

# 2. Revisa el pla
terraform plan -var="allowed_ip=$(curl -s https://checkip.amazonaws.com)/32"

# 3. Desplega
terraform apply -var="allowed_ip=$(curl -s https://checkip.amazonaws.com)/32"
```

En acabar, Terraform crea al directori de treball:

```text
bastion.pem       bastion.pub
private-1.pem     private-1.pub
private-2.pem     private-2.pub
ssh_config_per_connectar.txt
```

> Les claus `.pem` es creen amb `file_permission = "0400"` directament des de
> Terraform. Els fitxers `.pub` i el fitxer de configuració SSH també es generen
> localment; el `.gitignore` evita que es pugin al repositori.

### ⭐ Escalabilitat

El nombre d'instàncies privades, subxarxes privades, claus i objectes S3 escala
amb una sola variable:

```bash
# 3 instàncies privades (private-1, private-2 i private-3)
terraform apply -var="private_instance_count=3" \
                -var="allowed_ip=$(curl -s https://checkip.amazonaws.com)/32"
```

Les noves subxarxes es creen amb `cidrsubnet()` (`10.0.4.0/24`, …) i es
distribueixen automàticament entre les Zones de Disponibilitat.

---

## 🔧 Configuració local (post-apply)

```bash
chmod +x setup_ssh.sh
./setup_ssh.sh
```

L'script:

1. Mou `bastion.pem` i `private-*.pem` a `~/.ssh/`.
2. Aplica `chmod 400` a les claus privades.
3. Afegeix/actualitza el bloc de configuració a `~/.ssh/config` entre marcadors
   (`# >>> pt-1-6 ProxyJump config >>>` / `# <<< pt-1-6 ProxyJump config <<<`).
4. És **idempotent**: si s'executa diverses vegades, substitueix el bloc antic
   en lloc de duplicar-lo.

> Les claus privades reals es mouen a `~/.ssh/` i al directori de treball hi
> queda un **enllaç simbòlic** cap a la clau de `~/.ssh/`. Així Terraform no
> detecta que el fitxer ha desaparegut i `terraform plan` continua mostrant
> `No changes`. El contingut de la clau només existeix una vegada, a `~/.ssh/`.

---

## 🔌 Connexió

```bash
# Bastió
ssh bastion

# Instàncies privades a través del bastió (ProxyJump transparent)
ssh private-1
ssh private-2
ssh private-N
```

No cal cap `ssh -J` manual: el fitxer `~/.ssh/config` ja conté `ProxyJump bastion`
i la clau individual de cada instància.

### Verificació real

![Verificació ProxyJump](assets/verificacio-proxyjump.svg)

Sortida real capturada a `assets/verificacio-ssh.txt`:

```text
$ ssh bastion 'hostname; whoami; hostname -I'
ip-10-0-1-125
ubuntu
10.0.1.125

$ ssh private-1 'hostname; hostname -I'
ip-10-0-2-31
10.0.2.31

$ ssh private-2 'hostname; hostname -I'
ip-10-0-3-190
10.0.3.190

# Prova d'escalabilitat: terraform apply -var="private_instance_count=3"
$ ssh private-3 'hostname; hostname -I'
ip-10-0-4-31
10.0.4.31
```

També s'ha verificat la sortida a Internet de les privades a través del NAT
Gateway (les dues retornen la mateixa EIP del NAT):

```text
$ ssh private-1 'curl -s https://checkip.amazonaws.com'
52.21.184.205
$ ssh private-2 'curl -s https://checkip.amazonaws.com'
52.21.184.205
```

---

## 🔒 Verificació de seguretat i xarxa

| Comprovació | Resultat |
|---|---|
| Bastió amb IP Elàstica | `13.219.62.135` |
| Instàncies privades sense IP pública | `10.0.2.31` i `10.0.3.190` (`PublicIP = None`) |
| Subxarxes privades repartides | `us-east-1a` i `us-east-1b` |
| Ruta privada | `0.0.0.0/0 → nat-0d986dd5d8ea43b04` |
| Ruta pública | `0.0.0.0/0 → IGW` |
| Bucket S3 | `practiquescloud-pt16-356327733785-64a77ee2` |
| Public Access Block | Les 4 opcions a `true` |
| Ownership | `BucketOwnerEnforced` |
| Xifratge S3 | `AES256` |
| Claus públiques a S3 | `bastion.pub`, `private-1.pub`, `private-2.pub` |

La sortida completa d'EC2, subxarxes, taules de rutes i S3 és a
[`assets/verificacio-aws.txt`](assets/verificacio-aws.txt).

---

## 📝 Nota sobre el laboratori AWS (S3 i CloudFormation)

El compte de laboratori utilitzat té una **política SCP** que denega
`s3:GetBucketObjectLockConfiguration`. El proveïdor oficial d'AWS llegeix
aquesta configuració de manera obligatòria al recurs `aws_s3_bucket`, i per tant
el desplegament fallaria amb `AccessDenied`.

Per superar aquesta restricció **sense perdre cap requisit**, el bucket es crea
amb un stack de **CloudFormation** (`aws_cloudformation_stack`), que només fa
`CreateBucket` i no llegeix l'Object Lock. La resta de la configuració es
gestiona amb recursos natius de Terraform:

- `aws_s3_bucket_public_access_block`
- `aws_s3_bucket_ownership_controls`
- `aws_s3_bucket_server_side_encryption_configuration`
- `aws_s3_object` per a cada clau pública

En un compte AWS sense aquesta SCP, es podria substituir el stack per un
`aws_s3_bucket` normal sense canvis a la resta del codi.

---

## 🧹 Neteja

```bash
terraform destroy -var="allowed_ip=$(curl -s https://checkip.amazonaws.com)/32"
```

Si has canviat el nombre d'instàncies, passa la mateixa variable:

```bash
terraform destroy -var="private_instance_count=3" \
                  -var="allowed_ip=$(curl -s https://checkip.amazonaws.com)/32"
```

> El NAT Gateway i les IPs Elàstiques tenen cost mentre estan actius. Destrueix
> la infraestructura quan acabis la pràctica.

---

## 📚 Referències

- [Terraform — AWS Resource: NAT Gateway](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway)
- [Terraform — AWS Resource: EIP](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip)
- [Terraform — AWS Resource: aws_eip_association](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip_association)
- [Terraform — Resource: local_file](https://registry.terraform.io/providers/hashicorp/local/latest/docs/resources/file)
- [Terraform — AWS Resource: aws_key_pair](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/key_pair)
- [Terraform — TLS Resource: tls_private_key](https://registry.terraform.io/providers/hashicorp/tls/latest/docs/resources/private_key)
- [Terraform — templatefile Function](https://developer.hashicorp.com/terraform/language/functions/templatefile)
- [Terraform — AWS Resource: aws_s3_bucket_ownership_controls](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls)
- [Terraform — AWS Resource: aws_s3_object](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_object)

---

*Autor: Marc Hernandez Dominguez — ASIX2, Cloud Computing.*
