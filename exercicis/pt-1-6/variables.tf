# =============================================================================
# Variables del projecte
# =============================================================================
# Totes les variables que parametritzen el desplegament. Els valors per defecte
# permeten executar la pràctica sense cap fitxer .tfvars addicional.
# =============================================================================

# Regió d'AWS on es desplega tota la infraestructura.
variable "region" {
  description = "Regió d'AWS on es creen els recursos"
  type        = string
  default     = "us-east-1"
}

# Nom del projecte: s'utilitza als tags, als noms dels recursos i al bucket S3.
variable "project_name" {
  description = "Nom del projecte"
  type        = string
  default     = "practiquescloud"
}

# Nombre d'instàncies privades (i, per tant, de subxarxes privades i de claus).
# És la variable que permet escalar la infraestructura de forma transparent.
variable "private_instance_count" {
  description = "Nombre d'instàncies privades (i subxarxes privades) a crear"
  type        = number
  default     = 2

  validation {
    condition     = var.private_instance_count >= 1 && var.private_instance_count <= 10
    error_message = "private_instance_count ha d'estar entre 1 i 10."
  }
}

# Tipus d'instància EC2 (Free Tier amb t3.micro).
variable "instance_type" {
  description = "Tipus de les instàncies EC2 (bastió i privades)"
  type        = string
  default     = "t3.micro"
}

# Usuari per defecte de les AMIs oficials d'Ubuntu.
variable "ssh_user" {
  description = "Usuari SSH de les instàncies (ubuntu a les AMIs oficials)"
  type        = string
  default     = "ubuntu"
}

# Xarxa de la VPC en notació CIDR (10.0.0.0/16).
variable "vpc_cidr" {
  description = "CIDR de la VPC"
  type        = string
  default     = "10.0.0.0/16"
}

# Subxarxa pública on s'ubica el bastió i el NAT Gateway.
variable "public_subnet_cidr" {
  description = "CIDR de la subxarxa pública"
  type        = string
  default     = "10.0.1.0/24"
}

# IP (o rang CIDR) permesa per connectar per SSH al bastió.
# Important: canvia-ho per la teva IP pública, p. ex. 203.0.113.45/32.
variable "allowed_ip" {
  description = "CIDR permès per accedir per SSH al bastió (la teva IP pública /32)"
  type        = string
  default     = "77.224.213.247/32"
}

# Bloc CIDR base per a les subxarxes privades. El primer índex (2) reserva
# 10.0.0.0/24 i 10.0.1.0/24 per a la VPC i la subxarxa pública.
variable "private_subnet_base_index" {
  description = "Índex inicial de cidrsubnet per a les subxarxes privades"
  type        = number
  default     = 2
}
