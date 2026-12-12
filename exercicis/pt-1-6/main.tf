# =============================================================================
# Recursos principals de la pràctica pt-1-6
# =============================================================================
# Arquitectura:
#   - 1 VPC 10.0.0.0/16 amb DNS activat.
#   - 1 subxarxa pública 10.0.1.0/24 (bastió + NAT Gateway).
#   - N subxarxes privades amb CIDR dinàmic (cidrsubnet) repartides entre AZs.
#   - 1 Internet Gateway, 1 NAT Gateway amb EIP i taules de rutes.
#   - 1 bastió amb IP Elàstica fixa i N instàncies privades.
#   - 1 + N parells de claus SSH generats amb tls_private_key.
#   - 1 bucket S3 privat amb les 1 + N claus públiques.
# =============================================================================

# -----------------------------------------------------------------------------
# Dades auxiliars
# -----------------------------------------------------------------------------
# Zones de disponibilitat de la regió per repartir les subxarxes privades.
data "aws_availability_zones" "available" {
  state = "available"
}

# Identitat del compte, per fer únic el nom del bucket S3.
data "aws_caller_identity" "current" {}

# AMI oficial d'Ubuntu 24.04 LTS (Canonical), independent de la regió.
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

locals {
  azs = data.aws_availability_zones.available.names

  # Claus públiques que es pujaran al bucket S3 (1 bastió + N privades).
  public_keys = merge(
    { bastion = tls_private_key.bastion.public_key_openssh },
    {
      for i in range(var.private_instance_count) :
      "private-${i + 1}" => tls_private_key.private[i].public_key_openssh
    }
  )
}

# -----------------------------------------------------------------------------
# VPC
# -----------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-pt16-vpc"
  }
}

# -----------------------------------------------------------------------------
# Subxarxa pública (bastió + NAT Gateway)
# -----------------------------------------------------------------------------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = local.azs[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-pt16-public-subnet"
    Type = "public"
  }
}

# -----------------------------------------------------------------------------
# Subxarxes privades dinàmiques (N = private_instance_count)
# -----------------------------------------------------------------------------
# Els CIDR es calculen amb cidrsubnet a partir de 10.0.2.0/24:
#   10.0.2.0/24, 10.0.3.0/24, 10.0.4.0/24...
# Les AZs es reparteixen en rotació entre les zones disponibles.
resource "aws_subnet" "private" {
  count = var.private_instance_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + var.private_subnet_base_index)
  availability_zone       = local.azs[count.index % length(local.azs)]
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-pt16-private-subnet-${count.index + 1}"
    Type = "private"
  }
}

# -----------------------------------------------------------------------------
# Internet Gateway i taula de rutes pública
# -----------------------------------------------------------------------------
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-pt16-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-pt16-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# -----------------------------------------------------------------------------
# NAT Gateway (una sola EIP i un sol NAT per a totes les privades)
# -----------------------------------------------------------------------------
resource "aws_eip" "nat" {
  domain = "vpc"

  depends_on = [aws_internet_gateway.main]

  tags = {
    Name = "${var.project_name}-pt16-nat-eip"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  depends_on = [aws_internet_gateway.main]

  tags = {
    Name = "${var.project_name}-pt16-nat-gw"
  }
}

# Taula de rutes privada: sortida a Internet a través del NAT Gateway.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-pt16-private-rt"
  }
}

resource "aws_route_table_association" "private" {
  count = var.private_instance_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# -----------------------------------------------------------------------------
# Security Groups
# -----------------------------------------------------------------------------
# Bastió: SSH entrant només des de var.allowed_ip; sortint SSH només cap a les
# subxarxes privades.
resource "aws_security_group" "bastion" {
  name        = "${var.project_name}-pt16-bastion-sg"
  description = "SSH restringit a allowed_ip i egress SSH a les privades"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH des de la IP permesa"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ip]
  }

  egress {
    description = "SSH cap a les subxarxes privades"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = aws_subnet.private[*].cidr_block
  }

  tags = {
    Name = "${var.project_name}-pt16-bastion-sg"
  }
}

# Privades: SSH entrant només des del SG del bastió i des de si mateixes.
# Egress total permès (la sortida a Internet passa pel NAT Gateway).
resource "aws_security_group" "private" {
  name        = "${var.project_name}-pt16-private-sg"
  description = "SSH nomes des del bastio i entre instancies privades"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "SSH des del bastio"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion.id]
  }

  ingress {
    description = "SSH entre instancies privades"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    self        = true
  }

  egress {
    description = "Sortida a Internet a traves del NAT Gateway"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-pt16-private-sg"
  }
}

# -----------------------------------------------------------------------------
# Claus SSH: 1 bastió + N privades
# -----------------------------------------------------------------------------
resource "tls_private_key" "bastion" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "bastion" {
  key_name   = "${var.project_name}-pt16-bastion"
  public_key = tls_private_key.bastion.public_key_openssh
}

resource "local_file" "bastion_private_key" {
  content         = tls_private_key.bastion.private_key_pem
  filename        = "${path.module}/bastion.pem"
  file_permission = "0400"
}

resource "local_file" "bastion_public_key" {
  content         = tls_private_key.bastion.public_key_openssh
  filename        = "${path.module}/bastion.pub"
  file_permission = "0644"
}

resource "tls_private_key" "private" {
  count = var.private_instance_count

  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "private" {
  count = var.private_instance_count

  key_name   = "${var.project_name}-pt16-private-${count.index + 1}"
  public_key = tls_private_key.private[count.index].public_key_openssh
}

resource "local_file" "private_private_key" {
  count = var.private_instance_count

  content         = tls_private_key.private[count.index].private_key_pem
  filename        = "${path.module}/private-${count.index + 1}.pem"
  file_permission = "0400"
}

resource "local_file" "private_public_key" {
  count = var.private_instance_count

  content         = tls_private_key.private[count.index].public_key_openssh
  filename        = "${path.module}/private-${count.index + 1}.pub"
  file_permission = "0644"
}

# -----------------------------------------------------------------------------
# Instància Bastió + IP Elàstica
# -----------------------------------------------------------------------------
resource "aws_instance" "bastion" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.bastion.id]
  key_name                    = aws_key_pair.bastion.key_name
  associate_public_ip_address = true

  depends_on = [aws_internet_gateway.main]

  tags = {
    Name = "${var.project_name}-pt16-bastion"
    Role = "bastion"
  }
}

resource "aws_eip" "bastion" {
  domain = "vpc"

  depends_on = [aws_internet_gateway.main]

  tags = {
    Name = "${var.project_name}-pt16-bastion-eip"
  }
}

resource "aws_eip_association" "bastion" {
  allocation_id = aws_eip.bastion.id
  instance_id   = aws_instance.bastion.id
}

# -----------------------------------------------------------------------------
# Instàncies privades (N = private_instance_count)
# -----------------------------------------------------------------------------
# Cadascuna va a la seva pròpia subxarxa privada, sense IP pública i amb la
# seva clau SSH individual.
resource "aws_instance" "private" {
  count = var.private_instance_count

  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.private[count.index].id
  vpc_security_group_ids      = [aws_security_group.private.id]
  key_name                    = aws_key_pair.private[count.index].key_name
  associate_public_ip_address = false

  depends_on = [
    aws_nat_gateway.main,
    aws_route_table_association.private,
  ]

  tags = {
    Name  = "${var.project_name}-pt16-private-${count.index + 1}"
    Role  = "private"
    Index = count.index + 1
  }
}

# -----------------------------------------------------------------------------
# Bucket S3 privat amb les claus públiques (1 + N)
# -----------------------------------------------------------------------------
# NOTA: algunes comptes de laboratori (AWS Academy / VocLabs) tenen una política
# SCP que denega s3:GetBucketObjectLockConfiguration. El proveïdor AWS llegeix
# aquesta configuració a aws_s3_bucket i el desplegament fallaria. Per això el
# bucket es crea amb un stack de CloudFormation (que no fa aquesta lectura) i
# la resta de configuració (bloqueig públic, ownership, xifratge i objectes) es
# gestiona amb recursos natius de Terraform.
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

locals {
  bucket_name = lower("${var.project_name}-pt16-${data.aws_caller_identity.current.account_id}-${random_id.bucket_suffix.hex}")
}

resource "aws_cloudformation_stack" "keys_bucket" {
  name       = "${var.project_name}-pt16-keys-${random_id.bucket_suffix.hex}"
  on_failure = "DELETE"

  template_body = jsonencode({
    AWSTemplateFormatVersion = "2010-09-09"
    Description              = "Bucket S3 privat per a les claus publiques de pt-1-6"

    Resources = {
      KeysBucket = {
        Type = "AWS::S3::Bucket"
        Properties = {
          BucketName = local.bucket_name
        }
      }
    }

    Outputs = {
      BucketName = {
        Value = { Ref = "KeysBucket" }
      }
    }
  })

  tags = {
    Name = "${var.project_name}-pt16-keys"
  }
}

# Bloqueig total de l'accés públic al bucket.
resource "aws_s3_bucket_public_access_block" "keys" {
  bucket = aws_cloudformation_stack.keys_bucket.outputs["BucketName"]

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Propietat dels objectes en mans del compte del bucket.
resource "aws_s3_bucket_ownership_controls" "keys" {
  bucket = aws_cloudformation_stack.keys_bucket.outputs["BucketName"]

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Xifratge per defecte del bucket (AES256).
resource "aws_s3_bucket_server_side_encryption_configuration" "keys" {
  bucket = aws_cloudformation_stack.keys_bucket.outputs["BucketName"]

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Puja les 1 + N claus públiques (.pub) al bucket.
resource "aws_s3_object" "public_keys" {
  for_each = local.public_keys

  bucket       = aws_cloudformation_stack.keys_bucket.outputs["BucketName"]
  key          = "public-keys/${each.key}.pub"
  content      = each.value
  content_type = "text/plain"

  depends_on = [
    aws_s3_bucket_public_access_block.keys,
    aws_s3_bucket_ownership_controls.keys,
  ]
}

# -----------------------------------------------------------------------------
# Configuració SSH generada amb templatefile()
# -----------------------------------------------------------------------------
# Genera ssh_config_per_connectar.txt amb el bloc del bastió (EIP) i un bucle
# dinàmic per a private-1 .. private-N amb ProxyJump.
locals {
  ssh_config_content = templatefile("${path.module}/ssh_config.tpl", {
    bastion_ip = aws_eip.bastion.public_ip
    ssh_user   = var.ssh_user
    instances = [
      for i in range(var.private_instance_count) : {
        name = "private-${i + 1}"
        ip   = aws_instance.private[i].private_ip
        key  = "private-${i + 1}.pem"
      }
    ]
  })
}

resource "local_file" "ssh_config" {
  content         = local.ssh_config_content
  filename        = "${path.module}/ssh_config_per_connectar.txt"
  file_permission = "0600"
}
