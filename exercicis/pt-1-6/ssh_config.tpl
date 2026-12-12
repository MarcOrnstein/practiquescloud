# =============================================================================
# Plantilla de configuració SSH (ProxyJump)
# =============================================================================
# Generada per Terraform amb templatefile(). El bucle dinàmic crea un bloc
# Host per a cada instància privada (private-1 .. private-N), totes amb
# ProxyJump a través del bastió i la seva pròpia clau .pem dins de ~/.ssh/.
# =============================================================================

# -----------------------------------------------------------------------------
# Bastió: accés directe amb la seva IP Elàstica i la clau bastion.pem
# -----------------------------------------------------------------------------
Host bastion
    HostName ${bastion_ip}
    User ${ssh_user}
    IdentityFile ~/.ssh/bastion.pem
    IdentitiesOnly yes
    StrictHostKeyChecking accept-new

# -----------------------------------------------------------------------------
# Instàncies privades: salt transparent a través del bastió (ProxyJump)
# -----------------------------------------------------------------------------
%{ for instance in instances ~}
Host ${instance.name}
    HostName ${instance.ip}
    User ${ssh_user}
    IdentityFile ~/.ssh/${instance.key}
    ProxyJump bastion
    IdentitiesOnly yes
    StrictHostKeyChecking accept-new

%{ endfor ~}
