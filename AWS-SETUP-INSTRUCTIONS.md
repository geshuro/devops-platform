# Configuración de AWS CLI para DevOps Platform

## ✅ Progreso Actual

Ambas imágenes (backend y frontend) se han construido exitosamente con arquitectura **amd64** (compatible con EKS).

### Backend ✅
```
✅ Imagen construida: devops-platform/backend:latest
✅ Arquitectura: amd64 (compatible con EKS)
✅ Problema "exec format error" resuelto
```

### Frontend ✅  
```
✅ Imagen construida: devops-platform/frontend:latest
✅ Arquitectura: amd64 (compatible con EKS)
✅ Problema "exec /docker-entrypoint.sh: exec format error" resuelto
✅ Problema "bind() to 0.0.0.0:80 failed (13: Permission denied)" resuelto
✅ Nginx configurado para puerto no-privilegiado (8080)
```

## 🔧 Configurar AWS CLI

Para pushear la imagen a ECR, necesitas configurar AWS CLI:

### 1. Instalar AWS CLI (si no está instalado)

```bash
# macOS con Homebrew
brew install awscli

# O descargar desde AWS
curl "https://awscli.amazonaws.com/AWSCLIV2.pkg" -o "AWSCLIV2.pkg"
sudo installer -pkg AWSCLIV2.pkg -target /
```

### 2. Configurar Credenciales AWS

```bash
aws configure
```

Te pedirá:
- **AWS Access Key ID**: Tu access key
- **AWS Secret Access Key**: Tu secret key  
- **Default region name**: `us-east-1`
- **Default output format**: `json`

### 3. Verificar Configuración

```bash
# Verificar identidad
aws sts get-caller-identity

# Debería mostrar algo como:
# {
#     "UserId": "...",
#     "Account": "594671381337",
#     "Arn": "arn:aws:iam::594671381337:user/your-user"
# }
```

## 🚀 Pushear Imagen a ECR

Una vez configurado AWS CLI:

### 1. Autenticar con ECR

```bash
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 594671381337.dkr.ecr.us-east-1.amazonaws.com
```

### 2. Verificar/Crear Repositorios ECR

```bash
# Verificar/crear repositorio backend
aws ecr describe-repositories --repository-names devops-platform/backend --region us-east-1 || \
aws ecr create-repository --repository-name devops-platform/backend --region us-east-1

# Verificar/crear repositorio frontend
aws ecr describe-repositories --repository-names devops-platform/frontend --region us-east-1 || \
aws ecr create-repository --repository-name devops-platform/frontend --region us-east-1
```

### 3. Etiquetar y Pushear Imágenes

**Opción A: Script automatizado (Recomendado)**
```bash
# Construir y pushear ambas imágenes
./scripts/build-all-images.sh false latest
```

**Opción B: Manual**
```bash
# Backend
docker tag devops-platform/backend:latest 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:latest
docker push 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:latest

# Frontend
docker tag devops-platform/frontend:latest 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:latest
docker push 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:latest
```

## 🔄 Redesplegar en EKS

Una vez que la imagen esté en ECR:

### 1. Configurar kubectl para EKS

```bash
aws eks update-kubeconfig --region us-east-1 --name devops-platform-cluster
```

### 2. Verificar Conectividad

```bash
kubectl get nodes
kubectl get namespaces
```

### 3. Redesplegar Aplicaciones

```bash
# Redesplegar backend
kubectl rollout restart deployment/devops-platform-backend -n devops-platform

# Redesplegar frontend
kubectl rollout restart deployment/devops-platform-frontend -n devops-platform

# Verificar estado de ambos
kubectl get pods -n devops-platform

# Ver logs backend
kubectl logs -n devops-platform -l app.kubernetes.io/component=backend

# Ver logs frontend
kubectl logs -n devops-platform -l app.kubernetes.io/component=frontend
```

## 🏥 Verificar Health Check

### 1. Port Forward

```bash
kubectl port-forward -n devops-platform service/devops-platform-backend 8080:80
```

### 2. Probar Health Check

```bash
curl http://localhost:8080/health
```

Deberías ver una respuesta como:

```json
{
  "success": true,
  "message": "Service is healthy",
  "data": {
    "service": "br-devops-platform-backend",
    "version": "1.0.0",
    "aws_status": "healthy"
  }
}
```

## 🐛 Troubleshooting

### ✅ Errores "exec format error" Resueltos

#### Backend: "exec ./main: exec format error"
- ✅ **Causa**: Incompatibilidad de arquitectura (ARM64 vs AMD64)
- ✅ **Solución**: Dockerfile modificado para compilar Go específicamente para `linux/amd64`
- ✅ **Verificación**: `docker inspect devops-platform/backend:latest --format='{{.Architecture}}'` muestra `amd64`

#### Frontend: "exec /docker-entrypoint.sh: exec format error"
- ✅ **Causa**: Nginx container construido para ARM64 en lugar de AMD64
- ✅ **Solución**: Dockerfile modificado para usar `--platform=linux/amd64` en ambas etapas
- ✅ **Verificación**: `docker inspect devops-platform/frontend:latest --format='{{.Architecture}}'` muestra `amd64`

#### Frontend: "bind() to 0.0.0.0:80 failed (13: Permission denied)"
- ✅ **Causa**: Usuario no-root (nginx:101) intentando usar puerto privilegiado (80)
- ✅ **Solución**: 
  - Nginx configurado para puerto 8080 (no-privilegiado)
  - Archivos PID y logs movidos a /tmp (permisos de escritura)
  - Dockerfile usa USER nginx en lugar de root
- ✅ **Verificación**: `curl http://localhost:8080/health` responde "healthy"

### Error: AWS CLI no configurado

```bash
# Verificar configuración actual
aws configure list

# Reconfigurar si es necesario
aws configure
```

### Error: No access to ECR

Asegurar que tu usuario AWS tenga permisos para:
- `ecr:GetAuthorizationToken`
- `ecr:BatchCheckLayerAvailability`
- `ecr:GetDownloadUrlForLayer`
- `ecr:BatchGetImage`
- `ecr:PutImage`

### Error: Cluster EKS no accesible

```bash
# Verificar que el cluster existe
aws eks describe-cluster --name devops-platform-cluster --region us-east-1

# Actualizar kubeconfig
aws eks update-kubeconfig --region us-east-1 --name devops-platform-cluster
```

## 📋 Scripts Automatizados

### 🚀 Script Principal - Construir Todo

```bash
# Build local de ambas imágenes
./scripts/build-all-images.sh true

# Build y push a ECR de ambas imágenes
./scripts/build-all-images.sh false
```

### 🔧 Scripts Individuales Backend

```bash
# Build y push a ECR
./scripts/build-backend-image.sh

# Build local solamente
./scripts/build-local-backend.sh
```

### 🌐 Scripts Individuales Frontend

```bash
# Build y push a ECR
./scripts/build-frontend-image.sh

# Build local solamente
./scripts/build-local-frontend.sh
```

### 🔍 Verificación y Diagnóstico

```bash
# Verificar configuración EKS/IAM
./scripts/check-eks-iam-setup.sh
```

## 🎯 Resultado Esperado

Después de seguir estos pasos:

### Backend
1. ✅ Pod backend en estado `Running` (no más `CrashLoopBackOff`)
2. ✅ Health check responde en `/health`
3. ✅ No más error "exec ./main: exec format error"
4. ✅ Logs del backend muestran inicialización exitosa

### Frontend
1. ✅ Pod frontend en estado `Running` (no más `CrashLoopBackOff`)
2. ✅ Nginx sirve la aplicación Angular correctamente
3. ✅ No más error "exec /docker-entrypoint.sh: exec format error"
4. ✅ Aplicación accesible desde el navegador

### Sistema Completo
1. ✅ Ambos pods corriendo sin errores de arquitectura
2. ✅ Health checks pasando
3. ✅ Aplicación completamente funcional en EKS