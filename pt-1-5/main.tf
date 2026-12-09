# =============================================================================
# Recursos principals de la pràctica
# =============================================================================
# Conté la xarxa (VPC, subxarxes, Internet Gateway i taules de rutes), el
# Security Group, les instàncies EC2 públiques i privades i el bucket S3
# condicional. Tots els recursos porten el tag Project = var.project_name
# (també afegit globalment amb default_tags a provider.tf).
# =============================================================================

# -----------------------------------------------------------------------------
# Zona de disponibilitat
# -----------------------------------------------------------------------------
# Obtenim les zones de disponibilitat de la regió per repartir les subxarxes.
data "aws_availability_zones" "available" {
  state = "available"
}

# Identitat del compte, per construir un nom de bucket S3 únic i vàlid.
data "aws_caller_identity" "current" {}

# -----------------------------------------------------------------------------
# VPC
# -----------------------------------------------------------------------------
# Xarxa principal definida amb la variable vpc_cidr (per defecte 10.0.0.0/16).
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name    = "${var.project_name}-vpc"
    Project = var.project_name
  }
}

# -----------------------------------------------------------------------------
# Subxarxes públiques
# -----------------------------------------------------------------------------
# Es generen dinàmicament amb count = var.subnet_count. Els CIDRs es calculen
# amb cidrsubnet per evitar solapaments: 10.0.0.0/24, 10.0.1.0/24, ...
# Tenen map_public_ip_on_launch perquè les instàncies rebin IP pública.
resource "aws_subnet" "public" {
  count = var.subnet_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = element(data.aws_availability_zones.available.names, count.index)
  map_public_ip_on_launch = true

  tags = {
    Name    = "${var.project_name}-public-subnet-${count.index + 1}"
    Project = var.project_name
    Type    = "public"
  }
}

# -----------------------------------------------------------------------------
# Subxarxes privades
# -----------------------------------------------------------------------------
# Es generen dinàmicament amb count = var.subnet_count. Els CIDRs comencen
# després de les públiques (offset +subnet_count): 10.0.2.0/24, 10.0.3.0/24, ...
resource "aws_subnet" "private" {
  count = var.subnet_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + var.subnet_count)
  availability_zone       = element(data.aws_availability_zones.available.names, count.index)
  map_public_ip_on_launch = false

  tags = {
    Name    = "${var.project_name}-private-subnet-${count.index + 1}"
    Project = var.project_name
    Type    = "private"
  }
}

# -----------------------------------------------------------------------------
# Internet Gateway
# -----------------------------------------------------------------------------
# Permet la sortida/entrada a Internet de la VPC.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name    = "${var.project_name}-igw"
    Project = var.project_name
  }
}

# -----------------------------------------------------------------------------
# Taula de rutes pública
# -----------------------------------------------------------------------------
# Ruta per defecte (0.0.0.0/0) cap a l'Internet Gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name    = "${var.project_name}-public-rt"
    Project = var.project_name
  }
}

# Associació de la taula de rutes pública amb cada subxarxa pública.
resource "aws_route_table_association" "public" {
  count = var.subnet_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# -----------------------------------------------------------------------------
# Taula de rutes privada
# -----------------------------------------------------------------------------
# Les subxarxes privades no tenen sortida directa a Internet (sense NAT).
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name    = "${var.project_name}-private-rt"
    Project = var.project_name
  }
}

# Associació de la taula de rutes privada amb cada subxarxa privada.
resource "aws_route_table_association" "private" {
  count = var.subnet_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# -----------------------------------------------------------------------------
# Security Group
# -----------------------------------------------------------------------------
# Regles:
#   - HTTP (80) des de qualsevol IP.
#   - SSH (22) nomes des de var.my_ip.
#   - ICMP nomes des de l'interior de la VPC (var.vpc_cidr).
#   - Egress total (-1) a qualsevol IP.
resource "aws_security_group" "main" {
  name        = "${var.project_name}-sg"
  description = "HTTP obert, SSH restringit, ICMP intern i egress total"
  vpc_id      = aws_vpc.main.id

  # HTTP des de qualsevol IP.
  ingress {
    description = "HTTP des de qualsevol IP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # SSH nomes des de la xarxa indicada a my_ip.
  ingress {
    description = "SSH nomes des de var.my_ip"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  # ICMP nomes des de l'interior de la VPC.
  ingress {
    description = "ICMP nomes des de dins de la VPC"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.vpc_cidr]
  }

  # Tot el trafic de sortida permès.
  egress {
    description = "Tot el trafic de sortida"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${var.project_name}-sg"
    Project = var.project_name
  }
}

# -----------------------------------------------------------------------------
# Instàncies EC2 públiques
# -----------------------------------------------------------------------------
# count = instance_count * subnet_count. Cada instància s'assigna a una
# subxarxa pública mitjançant el mòdul (count.index % subnet_count) i rep IP
# pública. Depenen de l'IGW per garantir la connectivitat a Internet.
resource "aws_instance" "public" {
  count = var.instance_count * var.subnet_count

  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public[count.index % var.subnet_count].id
  vpc_security_group_ids      = [aws_security_group.main.id]
  associate_public_ip_address = true

  depends_on = [aws_internet_gateway.main]

  tags = {
    Name    = "${var.project_name}-public-instance-${count.index + 1}"
    Project = var.project_name
    Type    = "public"
  }
}

# -----------------------------------------------------------------------------
# Instàncies EC2 privades
# -----------------------------------------------------------------------------
# count = instance_count * subnet_count. Cada instància s'assigna a una
# subxarxa privada i NO rep IP pública.
resource "aws_instance" "private" {
  count = var.instance_count * var.subnet_count

  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.private[count.index % var.subnet_count].id
  vpc_security_group_ids      = [aws_security_group.main.id]
  associate_public_ip_address = false

  depends_on = [aws_route_table_association.private]

  tags = {
    Name    = "${var.project_name}-private-instance-${count.index + 1}"
    Project = var.project_name
    Type    = "private"
  }
}

# -----------------------------------------------------------------------------
# Bucket S3 condicional
# -----------------------------------------------------------------------------
# Només es crea si var.create_s3_bucket és true (count = 1). El nom inclou el
# project_name en minúscules i l'ID del compte per garantir que sigui únic.
resource "aws_s3_bucket" "main" {
  count = var.create_s3_bucket ? 1 : 0

  bucket = lower("${var.project_name}-${data.aws_caller_identity.current.account_id}-pt15")

  tags = {
    Name    = "${var.project_name}-bucket"
    Project = var.project_name
  }
}

# Bloqueja l'accés públic al bucket S3 (bona pràctica de seguretat).
resource "aws_s3_bucket_public_access_block" "main" {
  count = var.create_s3_bucket ? 1 : 0

  bucket = aws_s3_bucket.main[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
