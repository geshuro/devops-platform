# DevOps Platform - AWS Systems Manager Parameter Store Manager

Una plataforma web completa para gestionar parámetros en AWS Systems Manager Parameter Store, desarrollada con Golang (backend) y Angular (frontend), desplegada en Amazon EKS.

## 🏗️ Arquitectura

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Frontend      │    │    Backend      │    │   AWS Systems   │
│   (Angular)     │◄──►│   (Golang)      │◄──►│ Manager Param   │
│   Port: 4200    │    │   Port: 8080    │    │     Store       │
└─────────────────┘    └─────────────────┘    └─────────────────┘
        │                       │                       │
        └───────────────────────┼───────────────────────┘
                               │
                    ┌─────────────────┐
                    │   Amazon EKS    │
                    │   Kubernetes    │
                    └─────────────────┘
```

## 🚀 Características

### Backend (Golang)
- API REST completa para CRUD de parámetros
- Integración con AWS Systems Manager Parameter Store
- Autenticación básica HTTP
- Organización por entornos (dev, qas, prd) y proyectos
- Soporte para tipos String, StringList y SecureString
- Gestión de tags personalizados
- Health checks y métricas

### Frontend (Angular)
- Interfaz web responsiva con Bootstrap
- Listado paginado de parámetros con filtros
- Formularios para crear y editar parámetros
- Visualización segura de parámetros (valores ocultos para SecureString)
- Gestión de tags
- Integración con autenticación básica

### Kubernetes
- Despliegue completo en Amazon EKS
- Configuraciones de seguridad (NetworkPolicies, PodSecurityPolicies)
- Escalado automático (HPA)
- Load balancers para exposición externa
- Health checks y readiness probes

## 📋 Prerrequisitos

- **AWS CLI** configurado con credenciales
- **kubectl** configurado para tu cluster EKS
- **Docker** para construcción de imágenes
- **Go 1.21+** para desarrollo local del backend
- **Node.js 18+** y **npm** para desarrollo local del frontend

## 🛠️ Configuración Inicial

### 1. Configurar AWS

```bash
# Configurar AWS CLI
aws configure

# Crear IAM role para el ServiceAccount (reemplazar con tu ARN)
aws iam create-role --role-name DevOpsPlatformBackendRole \
  --assume-role-policy-document file://iam-trust-policy.json

# Adjuntar política para acceso a Systems Manager
aws iam attach-role-policy \
  --role-name DevOpsPlatformBackendRole \
  --policy-arn arn:aws:iam::aws:policy/AmazonSSMReadOnlyAccess

# Crear política personalizada para escritura en Parameter Store
aws iam put-role-policy \
  --role-name DevOpsPlatformBackendRole \
  --policy-name SSMParameterStoreAccess \
  --policy-document file://iam-ssm-policy.json
```

### 2. Configurar EKS

```bash
# Conectar kubectl a tu cluster EKS
aws eks update-kubeconfig --region us-east-1 --name tu-cluster-eks

# Verificar conexión
kubectl cluster-info
```

## 🚀 Despliegue

### Opción 1: Despliegue Automático

```bash
# 1. Construir y subir imágenes a ECR
./scripts/build-and-push.sh latest

# 2. Desplegar en Kubernetes
./scripts/deploy.sh dev latest
```

### Opción 2: Despliegue Manual

```bash
# 1. Construir imágenes Docker
docker build -f docker/backend.Dockerfile -t devops-platform/backend:latest .
docker build -f docker/frontend.Dockerfile -t devops-platform/frontend:latest .

# 2. Crear repositorios ECR
aws ecr create-repository --repository-name devops-platform/backend
aws ecr create-repository --repository-name devops-platform/frontend

# 3. Autenticarse con ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 594671381337.dkr.ecr.us-east-1.amazonaws.com

# 4. Etiquetar y subir imágenes
docker tag devops-platform/backend:latest 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:latest
docker tag devops-platform/frontend:latest 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:latest

docker push 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:latest
docker push 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:latest

# 5. Desplegar en Kubernetes
kubectl apply -f k8s/deploy-all.yaml
```

## 🔧 Desarrollo Local

### Backend

```bash
cd backend

# Instalar dependencias
go mod download

# Configurar variables de entorno
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=594671381337
export BASIC_AUTH_USER=admin
export BASIC_AUTH_PASS=admin123

# Ejecutar servidor
go run main.go
```

### Frontend

```bash
cd frontend

# Instalar dependencias
npm install

# Ejecutar servidor de desarrollo
npm start
```

### Docker Compose (Desarrollo)

```bash
# Ejecutar stack completo localmente
docker-compose up --build
```

## 🔐 Configuración de Seguridad

### Credenciales

Las credenciales se manejan a través de:
- **Kubernetes Secrets** para credenciales básicas
- **IAM Roles para ServiceAccounts** para acceso a AWS
- **AWS Systems Manager Parameter Store** para configuraciones sensibles

### Red

- **NetworkPolicies** limitan el tráfico entre pods
- **SecurityContexts** ejecutan contenedores como usuarios no privilegiados
- **PodSecurityPolicies** previenen escalaciones de privilegios

## 📊 Monitoreo

### Health Checks

- **Backend**: `GET /health`
- **Frontend**: `GET /health`

### Logs

```bash
# Ver logs del backend
kubectl logs -f deployment/devops-platform-backend -n devops-platform

# Ver logs del frontend
kubectl logs -f deployment/devops-platform-frontend -n devops-platform
```

### Métricas

```bash
# Ver estado de los pods
kubectl get pods -n devops-platform

# Ver HPA status
kubectl get hpa -n devops-platform

# Ver eventos
kubectl get events -n devops-platform --sort-by=.metadata.creationTimestamp
```

## 🌐 Acceso a la Aplicación

Una vez desplegado, obtén las URLs de acceso:

```bash
# Frontend URL
kubectl get service devops-platform-frontend-external -n devops-platform

# Backend URL (para testing directo de API)
kubectl get service devops-platform-backend-external -n devops-platform
```

## 📝 API Endpoints

### Parámetros

- `GET /api/v1/parameters` - Listar parámetros (con filtros)
- `POST /api/v1/parameters` - Crear parámetro
- `GET /api/v1/parameters/{env}/{project}/{name}` - Obtener parámetro específico
- `PUT /api/v1/parameters/{env}/{project}/{name}` - Actualizar parámetro
- `DELETE /api/v1/parameters/{env}/{project}/{name}` - Eliminar parámetro
- `GET /api/v1/parameters/{env}/{project}/{name}/history` - Historial del parámetro

### Información

- `GET /api/v1/environments` - Listar entornos disponibles
- `GET /api/v1/parameter-types` - Listar tipos de parámetros
- `GET /health` - Health check

## 🔧 Configuración Avanzada

### Variables de Entorno

#### Backend
- `PORT`: Puerto del servidor (default: 8080)
- `AWS_REGION`: Región de AWS (default: us-east-1)
- `AWS_ACCOUNT_ID`: ID de cuenta de AWS
- `BASIC_AUTH_USER`: Usuario para autenticación básica
- `BASIC_AUTH_PASS`: Contraseña para autenticación básica
- `PARAMETER_PREFIX`: Prefijo para parámetros (default: /devops-platform)

#### Frontend
- `API_URL`: URL del backend API

### Personalización

#### Entornos
Para agregar nuevos entornos, edita:
- `backend/models/parameter.go`
- `frontend/src/app/models/parameter.model.ts`

#### Tipos de Parámetros
Los tipos soportados son:
- `String`: Texto plano
- `StringList`: Lista separada por comas
- `SecureString`: Encriptado con KMS

## 🚨 Troubleshooting

### Problemas Comunes

1. **Error de permisos AWS**
   ```bash
   # Verificar credenciales
   aws sts get-caller-identity
   
   # Verificar políticas del role
   aws iam list-attached-role-policies --role-name DevOpsPlatformBackendRole
   ```

2. **Pod no inicia**
   ```bash
   # Ver eventos del pod
   kubectl describe pod <pod-name> -n devops-platform
   
   # Ver logs
   kubectl logs <pod-name> -n devops-platform
   ```

3. **LoadBalancer no obtiene IP externa**
   ```bash
   # Verificar AWS Load Balancer Controller
   kubectl get pods -n kube-system | grep aws-load-balancer
   
   # Ver eventos del servicio
   kubectl describe service devops-platform-frontend-external -n devops-platform
   ```

## 📚 Estructura del Proyecto

```
br-devops-platform/
├── backend/                 # Backend en Golang
│   ├── config/             # Configuración
│   ├── handlers/           # Controladores HTTP
│   ├── middleware/         # Middlewares
│   ├── models/             # Modelos de datos
│   ├── services/           # Lógica de negocio
│   ├── go.mod              # Dependencias Go
│   └── main.go             # Punto de entrada
├── frontend/               # Frontend en Angular
│   ├── src/app/            # Código fuente Angular
│   ├── angular.json        # Configuración Angular
│   ├── package.json        # Dependencias npm
│   └── tsconfig.json       # Configuración TypeScript
├── k8s/                    # Manifiestos Kubernetes
│   ├── namespace.yaml      # Namespace
│   ├── configmap.yaml      # ConfigMap
│   ├── secret.yaml         # Secrets
│   ├── serviceaccount.yaml # ServiceAccount y RBAC
│   ├── *-deployment.yaml   # Deployments
│   ├── *-service.yaml      # Services
│   ├── ingress.yaml        # Ingress
│   ├── hpa.yaml            # HorizontalPodAutoscaler
│   └── deploy-all.yaml     # Todos los recursos
├── docker/                 # Dockerfiles
│   ├── backend.Dockerfile  # Dockerfile del backend
│   ├── frontend.Dockerfile # Dockerfile del frontend
│   └── nginx.conf          # Configuración nginx
├── scripts/                # Scripts de utilidad
│   ├── build-and-push.sh   # Construir y subir imágenes
│   └── deploy.sh           # Script de despliegue
├── docker-compose.yml      # Para desarrollo local
└── README.md               # Este archivo
```

## 🤝 Contribuir

1. Fork el proyecto
2. Crea una rama para tu feature (`git checkout -b feature/AmazingFeature`)
3. Commit tus cambios (`git commit -m 'Add some AmazingFeature'`)
4. Push a la rama (`git push origin feature/AmazingFeature`)
5. Abre un Pull Request

## 📄 Licencia

Este proyecto está bajo la Licencia MIT - ver el archivo [LICENSE](LICENSE) para detalles.

## 👥 Autores

- **DevOps Team** - *Desarrollo inicial* - Tu equipo aquí

## 🙏 Agradecimientos

- AWS Systems Manager Parameter Store
- Kubernetes community
- Angular y Go communities