# =============================================================================
# Outputs del desplegament
# =============================================================================
# Retornen els identificadors i les IPs de totes les instàncies (públiques i
# privades) i el nom del bucket S3 només si s'ha creat.
# =============================================================================

# IDs de les instàncies públiques.
output "public_instance_ids" {
  description = "IDs de les instàncies EC2 públiques"
  value       = aws_instance.public[*].id
}

# IDs de les instàncies privades.
output "private_instance_ids" {
  description = "IDs de les instàncies EC2 privades"
  value       = aws_instance.private[*].id
}

# IPs públiques de les instàncies públiques.
output "public_instance_public_ips" {
  description = "IPs públiques de les instàncies públiques"
  value       = aws_instance.public[*].public_ip
}

# IPs privades de les instàncies públiques.
output "public_instance_private_ips" {
  description = "IPs privades de les instàncies públiques"
  value       = aws_instance.public[*].private_ip
}

# IPs privades de les instàncies privades.
output "private_instance_private_ips" {
  description = "IPs privades de les instàncies privades"
  value       = aws_instance.private[*].private_ip
}

# Tots els IDs de les instàncies (públiques i privades).
output "instance_ids" {
  description = "IDs de totes les instàncies EC2 (públiques i privades)"
  value       = concat(aws_instance.public[*].id, aws_instance.private[*].id)
}

# Totes les IPs públiques (les privades no en tenen i apareixen buides).
output "instance_public_ips" {
  description = "IPs públiques de totes les instàncies"
  value       = aws_instance.public[*].public_ip
}

# Totes les IPs privades (públiques i privades).
output "instance_private_ips" {
  description = "IPs privades de totes les instàncies"
  value       = concat(aws_instance.public[*].private_ip, aws_instance.private[*].private_ip)
}

# Nom del bucket S3, protegit quan create_s3_bucket = false.
# one() retorna null si la llista està buida (bucket no creat).
output "s3_bucket_name" {
  description = "Nom del bucket S3 creat (null si no s'ha creat)"
  value       = one(aws_s3_bucket.main[*].bucket)
}

# ID de la VPC creada.
output "vpc_id" {
  description = "ID de la VPC"
  value       = aws_vpc.main.id
}

# IDs de les subxarxes públiques i privades.
output "public_subnet_ids" {
  description = "IDs de les subxarxes públiques"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs de les subxarxes privades"
  value       = aws_subnet.private[*].id
}
