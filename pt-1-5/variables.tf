# =============================================================================
# Variables del projecte
# =============================================================================
# Totes les variables que parametritzen el desplegament. Els valors per defecte
# permeten executar la pràctica sense cap fitxer .tfvars addicional.
# =============================================================================

# Regió d'AWS on es desplegarà tota la infraestructura.
variable "region" {
  description = "Regió d'AWS on es creen els recursos"
  type        = string
  default     = "us-east-1"
}

# Nom del projecte. S'utilitza als tags i al nom del bucket S3.
variable "project_name" {
  description = "Nom del projecte"
  type        = string
  default     = "practiquescloud"
}

# Nombre d'instàncies que es creen a CADA subxarxa (pública i privada).
variable "instance_count" {
  description = "Nombre d'instàncies per subxarxa"
  type        = number
  default     = 1
}

# Nombre de subxarxes de cada tipus (públiques i privades).
variable "subnet_count" {
  description = "Nombre de subxarxes per cada tipus (públic i privat)"
  type        = number
  default     = 2
}

# Tipus d'instància EC2.
variable "instance_type" {
  description = "Tipus de les instàncies EC2"
  type        = string
  default     = "t3.micro"
}

# AMI de la instància. Cadena de text que representa la imatge d'AWS.
variable "instance_ami" {
  description = "ID de la imatge (AMI) d'AWS per a les instàncies"
  type        = string
  default     = "ami-04b938437b69a2c9c"
}

# Activa o desactiva la creació del bucket S3.
variable "create_s3_bucket" {
  description = "Si és cert, es crea el bucket S3"
  type        = bool
  default     = true
}

# Xarxa de la VPC en notació CIDR (10.0.0.0 amb màscara 255.255.0.0 = /16).
variable "vpc_cidr" {
  description = "CIDR de la VPC"
  type        = string
  default     = "10.0.0.0/16"
}

# Xarxa permesa per SSH (per defecte qualsevol xarxa).
variable "my_ip" {
  description = "CIDR permès per a SSH (per defecte qualsevol IP)"
  type        = string
  default     = "0.0.0.0/0"
}
