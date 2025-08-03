#!/bin/bash
# Script para construir la imagen del frontend con la arquitectura correcta

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Variables
REGION="us-east-1"
ACCOUNT_ID="594671381337"
REPOSITORY="devops-platform/frontend"
TAG="${1:-latest}"
IMAGE_URI="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/${REPOSITORY}:${TAG}"

echo -e "${YELLOW}🌐 Construyendo imagen del frontend para EKS...${NC}"
echo "========================================================="
echo "Imagen: $IMAGE_URI"
echo "Plataforma: linux/amd64"
echo ""

# Verificar que estamos en el directorio correcto
if [ ! -f "docker/frontend.Dockerfile" ]; then
    echo -e "${RED}❌ Error: Dockerfile no encontrado. Ejecutar desde el root del proyecto.${NC}"
    exit 1
fi

# Verificar que Docker esté corriendo
if ! docker info &> /dev/null; then
    echo -e "${RED}❌ Error: Docker no está corriendo${NC}"
    exit 1
fi

# Configurar buildx si no existe
if ! docker buildx ls | grep -q "multiarch"; then
    echo -e "${YELLOW}🔧 Configurando Docker buildx...${NC}"
    docker buildx create --name multiarch --use --bootstrap
fi

# Autenticar con ECR
echo -e "${YELLOW}🔐 Autenticando con ECR...${NC}"
aws ecr get-login-password --region $REGION | docker login --username AWS --password-stdin $ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com

# Verificar que el repositorio existe
if ! aws ecr describe-repositories --repository-names $REPOSITORY --region $REGION &> /dev/null; then
    echo -e "${YELLOW}📦 Creando repositorio ECR...${NC}"
    aws ecr create-repository --repository-name $REPOSITORY --region $REGION
fi

# Construir y pushear la imagen
echo -e "${YELLOW}🏗️  Construyendo imagen...${NC}"
docker buildx build \
    --platform linux/amd64 \
    --file docker/frontend.Dockerfile \
    --tag $IMAGE_URI \
    --push \
    .

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Imagen construida y pusheada exitosamente!${NC}"
    echo -e "   Imagen: $IMAGE_URI"
    echo -e "   Plataforma: linux/amd64"
    echo ""
    echo -e "${YELLOW}📝 Próximos pasos:${NC}"
    echo "   1. Redesplegar en Kubernetes:"
    echo "      kubectl rollout restart deployment/devops-platform-frontend -n devops-platform"
    echo ""
    echo "   2. Verificar el despliegue:"
    echo "      kubectl get pods -n devops-platform -l app.kubernetes.io/component=frontend"
    echo ""
    echo "   3. Ver logs:"
    echo "      kubectl logs -n devops-platform -l app.kubernetes.io/component=frontend"
else
    echo -e "${RED}❌ Error construyendo la imagen${NC}"
    exit 1
fi