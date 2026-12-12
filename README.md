# practiquescloud

Pràctiques del mòdul de **Cloud Computing (ASIX2)** — Marc Hernandez Dominguez.

## Exercicis

### Pràctica 1.6 (Pt1.6) — VPC segura, Bastion Host, N instàncies privades i ProxyJump

Desplegament amb **Terraform** d'una VPC (`10.0.0.0/16`) a `us-east-1` amb
**1 subxarxa pública** i **N subxarxes privades** generades dinàmicament amb
`cidrsubnet()` i repartides entre Zones de Disponibilitat. Inclou **NAT Gateway**,
**Bastion Host amb IP Elàstica**, **N instàncies privades escalables**, **1 + N
claus SSH** generades amb `tls_private_key`, accés transparent amb **ProxyJump**
i **bucket S3 privat** amb les claus públiques.

- 📄 [Documentació de la Pràctica 1.6](exercicis/pt-1-6/README.md)
- 💻 [Codi Terraform](exercicis/pt-1-6/main.tf)
- 🖼️ [Diagrama i evidències](exercicis/pt-1-6/assets/)

### Pràctica 1.5 (Pt1.5) — VPC amb subxarxes públiques i privades, EC2 i S3

Desplegament amb **Terraform** d'una VPC (`10.0.0.0/16`) amb **2 subxarxes
públiques** i **2 privades** generades dinàmicament, Internet Gateway, taules de
rutes, Security Group (HTTP, SSH, ICMP intern i egress), **instàncies EC2
públiques i privades** `t3.micro` i un **bucket S3 condicional**.

- 📄 [Documentació de la Pràctica 1.5](pt-1-5/README.md)
- 💻 [Codi Terraform](pt-1-5/main.tf)
- 🖼️ [Assets](pt-1-5/assets/)

### Pràctica 2.2 (Pt2.2) — VPC-03, subxarxes públiques i 2 instàncies EC2

Desplegament amb **Terraform** d'una VPC `VPC-03` (`10.0.0.0/16`) a `us-east-1`, amb
dues subxarxes públiques (`10.0.1.0/24` a `us-east-1a` i `10.0.2.0/24` a `us-east-1b`),
Internet Gateway, taula de rutes pública, Security Group (SSH, ICMP intern i egress)
i **2 instàncies EC2 `t3.micro`** amb Amazon Linux 2023 (`ec2-a` i `ec2-b`).

![Topologia de la Pràctica 2.2](pt2-2/assets/topologia.png)

- 📄 [Documentació de la Pràctica 2.2](pt2-2/README.md)
- 💻 [Codi Terraform](pt2-2/main.tf)
- 🖼️ [Imatges del desplegament](pt2-2/assets/)

### Exercici 2 — VPC personalitzada i 6 instàncies EC2

Desplegament amb **Terraform** d'una VPC `10.0.0.0/16` a `us-east-1`, amb 3 subxarxes
a `us-east-1a` (`10.0.1.0/24`, `10.0.2.0/24`, `10.0.3.0/24`) i **6 instàncies EC2
`t3.micro`** amb Amazon Linux 2023 (2 per subxarxa).

![Topologia de l'Exercici 2](https://raw.githubusercontent.com/MarcOrnstein/practiquescloud/8e8f7fb595ccdb3eb978df7b47226711e41df3b2/pt1-4-ex2/assets/topologia.png)

- 📄 [Documentació de l'Exercici 2](pt1-4-ex2/README.md)
- 💻 [Codi Terraform](pt1-4-ex2/main.tf)
- 🖼️ [Imatges del desplegament](pt1-4-ex2/assets/)

### Exercici 1 — 2 instàncies EC2 amb Terraform

Desplegament amb **Terraform** de 2 instàncies `t3.micro` amb Amazon Linux 2023 a la VPC
per defecte de `us-east-1`.

- 📄 [Documentació de l'Exercici 1](pt1-4-ex1/README.md)
- 💻 [Codi Terraform](pt1-4-ex1/main.tf)

---

*Autor: Marc Hernandez Dominguez — ASIX2, Cloud Computing.*
