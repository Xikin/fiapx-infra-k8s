output "cluster_name" {
  description = "Nome do cluster EKS"
  value       = aws_eks_cluster.this.name
}

output "update_kubeconfig_command" {
  description = "Aponta o kubectl local para o cluster"
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${aws_eks_cluster.this.name}"
}

output "bucket" {
  description = "Bucket dos vídeos e zips"
  value       = aws_s3_bucket.videos.id
}
