# fiapx-infra-k8s

Infraestrutura como código do **cluster do FIAP X** (Hackathon SOAT, fase 5), em Terraform:
rede, EKS, repositórios de imagem, bucket dos vídeos e, dentro do cluster, RabbitMQ e Redis
só com TLS. É o primeiro deploy do projeto: os outros repositórios leem o que ele publica no SSM.

| Repositório | Papel |
| --- | --- |
| [fiapx-video-api](https://github.com/Xikin/fiapx-video-api) | Upload, status e download dos vídeos |
| [fiapx-video-processor](https://github.com/Xikin/fiapx-video-processor) | Worker que extrai os frames |
| [fiapx-auth-lambda](https://github.com/Xikin/fiapx-auth-lambda) | Cadastro, login e API Gateway |
| **fiapx-infra-k8s** (este) | VPC, EKS, ECR, S3, RabbitMQ e Redis |
| [fiapx-infra-db](https://github.com/Xikin/fiapx-infra-db) | RDS PostgreSQL da Video API |

## Arquitetura

```mermaid
flowchart LR
    subgraph vpc["VPC 10.0.0.0/16 · 2 AZs · sem NAT"]
        subgraph pub["Subnets públicas"]
            subgraph eks["EKS · nós t3.medium (2 a 4)"]
                subgraph app["namespace fiapx"]
                    api["Video API"]
                    worker["Video Processor"]
                end
                subgraph plat["namespace plataforma"]
                    rmq[("RabbitMQ 4.1<br/>amqps 5671")]
                    redis[("Redis 7.4<br/>rediss 6379")]
                end
            end
        end
        subgraph priv["Subnets privadas"]
            rds[("RDS · fiapx-infra-db")]
        end
    end
    s3[("S3 · vídeos e zips<br/>só TLS")]
    ecr[("ECR · video-api<br/>video-processor")]
    ssm[("SSM /fiapx/&lt;env&gt;/")]

    api -->|TLS| rmq
    worker -->|TLS| rmq
    api -->|TLS| redis
    api -->|TLS| rds
    api --> s3
    worker --> s3
    ecr -.-> eks
    eks -.->|"rede, cluster, URLs"| ssm
```

- **TLS em tudo que sai do pod:** o Terraform cria uma CA própria e um certificado para
  `rabbitmq.plataforma.svc.cluster.local` e `redis.plataforma.svc.cluster.local`. O RabbitMQ só
  escuta `amqps` e o Redis só `rediss`. As aplicações confiam na CA com
  `NODE_EXTRA_CA_CERTS`, sem mudar código. O bucket recusa qualquer acesso sem TLS.
- **Só as aplicações falam com o broker e o cache:** uma NetworkPolicy no namespace `plataforma`
  aceita conexões apenas do namespace `fiapx`. Outra bloqueia o IMDS para o RabbitMQ e o Redis, que
  assim não alcançam as credenciais da LabRole do nó; o namespace exige o Pod Security `restricted`.
- **Senhas e chave privada:** geradas pelo Terraform e guardadas no SSM como `SecureString`. O deploy
  cria os Secrets do Kubernetes a partir delas; nada vai para o Git.

## Contrato com os outros repositórios (SSM)

| Parâmetro em `/fiapx/<env>/` | Tipo | Quem lê |
| --- | --- | --- |
| `network/vpc_id`, `network/private_subnet_ids`, `eks/node_security_group_id` | String | fiapx-infra-db |
| `eks/cluster_name` | String | deploy da API e do worker |
| `ecr/video_api_repository`, `ecr/video_processor_repository` | String | deploy da API e do worker |
| `s3/bucket` | String | API e worker (`S3_BUCKET`) |
| `mensageria/rabbitmq_url` | SecureString | API e worker (`RABBITMQ_URL`, `amqps://`) |
| `cache/redis_url` | SecureString | API (`REDIS_URL`, `rediss://`) |
| `plataforma/tls_ca_crt` | String | API e worker (montada em `NODE_EXTRA_CA_CERTS`) |
| `video-api/endpoint` | String | fiapx-auth-lambda; nasce provisório e o deploy da API sobrescreve |

Os parâmetros `plataforma/*` restantes (senhas, cookie, certificado e chave do servidor) são de uso
interno do deploy deste repositório.

## Decisões para o AWS Academy

| Escolha | Por quê |
| --- | --- |
| LabRole para cluster e nós | O Learner Lab não deixa criar roles |
| Sem NAT Gateway, nós em subnets públicas | O NAT custa cerca de US$ 1 por dia; os nós só recebem tráfego dos load balancers e do próprio cluster |
| RabbitMQ e Redis dentro do cluster | O worker usa filas quorum, que no Amazon MQ exigem um cluster de 3 nós; dentro do EKS saem de graça |
| CA própria em vez de certificado público | Os endereços são internos do cluster (`*.svc.cluster.local`) |
| Chaves gerenciadas pela AWS (S3, ECR, SSM) e sem flow logs | A LabRole não administra KMS nem cria roles de entrega |
| `force_destroy` no bucket e no ECR | No lab o destroy é rotina |

Os itens do Checkov que não se aplicam estão pulados no próprio código, cada um com o motivo.

## Como rodar

Pré-requisitos: Terraform 1.10+, AWS CLI, kubectl e as credenciais do Learner Lab.

```bash
./bootstrap/backend.sh            # uma vez: cria o bucket do state
cp terraform.tfvars.example terraform.tfvars
terraform init \
  -backend-config="bucket=<bucket-do-state>" \
  -backend-config="region=us-east-1" \
  -backend-config="key=infra-k8s/prod/terraform.tfstate"
terraform apply
```

Depois do apply, o passo de plataforma do `deploy.yml` sobe o RabbitMQ e o Redis. Para fazer à mão,
siga os mesmos comandos daquele passo.

Ordem dos deploys: `fiapx-infra-k8s` → `fiapx-infra-db` → `fiapx-video-api` e `fiapx-video-processor` → `fiapx-auth-lambda`.

## CI/CD

| Workflow | Quando | O que faz |
| --- | --- | --- |
| `ci.yml` | PR e push em `main` | `terraform fmt`, `validate`, Checkov e gitleaks; não precisa de AWS |
| `deploy.yml` | Merge em `main` ou manual (com opção de destroy) | `terraform apply`, Secrets e manifestos da plataforma; pulado com aviso sem os secrets do lab |

Secrets do repositório: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`
(AWS Details → AWS CLI no Learner Lab, valem 4 h) e `TF_STATE_BUCKET`.
