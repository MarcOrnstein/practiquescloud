# =============================================================================
# Outputs del desplegament
# =============================================================================
# Exposen la IP Elàstica del bastió, les IPs privades de les N instàncies, els
# identificadors de xarxa, el bucket S3 i el fitxer de configuració SSH.
# =============================================================================

# IP Elàstica fixa del bastió (punt d'entrada SSH).
output "bastion_public_ip" {
  description = "IP Elàstica pública del bastió"
  value       = aws_eip.bastion.public_ip
}

# Alias de la IP Elàstica, per comoditat.
output "bastion_elastic_ip" {
  description = "IP Elàstica (EIP) associada al bastió"
  value       = aws_eip.bastion.public_ip
}

output "bastion_allocation_id" {
  description = "ID d'assignació de la IP Elàstica del bastió"
  value       = aws_eip.bastion.id
}

output "bastion_instance_id" {
  description = "ID de la instància EC2 del bastió"
  value       = aws_instance.bastion.id
}

# IPs privades de les N instàncies (en ordre private-1 .. private-N).
output "private_instance_private_ips" {
  description = "IPs privades de les instàncies privades"
  value       = aws_instance.private[*].private_ip
}

output "private_instance_ids" {
  description = "IDs de les instàncies EC2 privades"
  value       = aws_instance.private[*].id
}

# Xarxa.
output "vpc_id" {
  description = "ID de la VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID de la subxarxa pública"
  value       = aws_subnet.public.id
}

output "private_subnet_ids" {
  description = "IDs de les subxarxes privades"
  value       = aws_subnet.private[*].id
}

output "private_subnet_cidrs" {
  description = "CIDRs de les subxarxes privades"
  value       = aws_subnet.private[*].cidr_block
}

output "nat_gateway_id" {
  description = "ID del NAT Gateway"
  value       = aws_nat_gateway.main.id
}

# Emmagatzematge de claus públiques.
output "s3_bucket_name" {
  description = "Nom del bucket S3 privat que conté les claus públiques"
  value       = aws_cloudformation_stack.keys_bucket.outputs["BucketName"]
}

output "s3_public_key_objects" {
  description = "Claus públiques (.pub) pujades al bucket S3"
  value       = [for object in aws_s3_object.public_keys : object.key]
}

# Configuració SSH generada localment.
output "ssh_config_file" {
  description = "Fitxer local amb la configuració ProxyJump generada"
  value       = local_file.ssh_config.filename
}

output "ssh_connection_commands" {
  description = "Ordres SSH per connectar al bastió i a cada instància privada"
  value = concat(
    ["ssh bastion"],
    [for i in range(var.private_instance_count) : "ssh private-${i + 1}"]
  )
}
