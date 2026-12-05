resource "aws_eks_cluster" "this" {
  #checkov:skip=CKV_AWS_39:O runner do GitHub precisa do endpoint público para o kubectl do deploy.
  #checkov:skip=CKV_AWS_38:Sem faixa fixa de IP: os runners do GitHub mudam de IP; o acesso exige credencial IAM.
  #checkov:skip=CKV_AWS_58:Criptografar secrets com KMS exige uma CMK, fora do alcance da LabRole.
  name     = local.name
  role_arn = data.aws_iam_role.lab.arn
  version  = var.kubernetes_version

  vpc_config {
    subnet_ids              = [for s in aws_subnet.public : s.id]
    endpoint_public_access  = true
    endpoint_private_access = true
  }

  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  enabled_cluster_log_types = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
}

resource "aws_eks_node_group" "this" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${local.name}-ng"
  node_role_arn   = data.aws_iam_role.lab.arn
  subnet_ids      = [for s in aws_subnet.public : s.id]
  instance_types  = var.node_instance_types

  scaling_config {
    desired_size = var.node_min_size
    min_size     = var.node_min_size
    max_size     = var.node_max_size
  }

  update_config {
    max_unavailable = 1
  }

  # Depois de criado, quem decide a quantidade de nós é o autoscaling.
  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}

resource "aws_eks_addon" "this" {
  # vpc-cni com NetworkPolicy ligada; ebs-csi para o volume do RabbitMQ; metrics-server para o HPA.
  for_each = {
    "vpc-cni"            = jsonencode({ enableNetworkPolicy = "true" })
    "kube-proxy"         = null
    "coredns"            = null
    "metrics-server"     = null
    "aws-ebs-csi-driver" = null
  }

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.key
  configuration_values        = each.value
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.this]
}
