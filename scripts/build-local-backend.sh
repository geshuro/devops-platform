#!/bin/bash
# Script para construir la imagen del backend localmente (sin push a ECR)

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Variables
REPOSITORY="devops-platform/backend"
TAG="${1:-latest}"
LOCAL_IMAGE="${REPOSITORY}:${TAG}"

echo -e "${YELLOW}🐳 Construyendo imagen del backend localmente...${NC}"
echo "================================================="
echo "Imagen: $LOCAL_IMAGE"
echo "Plataforma: linux/amd64"
echo ""

# Verificar que estamos en el directorio correcto
if [ ! -f "docker/backend.Dockerfile" ]; then
    echo -e "${RED}❌ Error: Dockerfile no encontrado. Ejecutar desde el root del proyecto.${NC}"
    exit 1
fi

# Verificar que Docker esté corriendo
if ! docker info &> /dev/null; then
    echo -e "${RED}❌ Error: Docker no está corriendo${NC}"
    exit 1
fi

# Construir la imagen para arquitectura amd64
echo -e "${YELLOW}🏗️  Construyendo imagen...${NC}"
docker build \
    --platform linux/amd64 \
    --file docker/backend.Dockerfile \
    --tag $LOCAL_IMAGE \
    .

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Imagen construida exitosamente!${NC}"
    echo -e "   Imagen: $LOCAL_IMAGE"
    echo -e "   Plataforma: linux/amd64"
    echo ""
    
    # Verificar la arquitectura de la imagen
    echo -e "${YELLOW}🔍 Verificando arquitectura de la imagen...${NC}"
    docker inspect $LOCAL_IMAGE --format='{{.Architecture}}'
    
    echo ""
    echo -e "${YELLOW}📝 Próximos pasos para usar esta imagen:${NC}"
    echo ""
    echo -e "${YELLOW}Opción 1: Push manual a ECR (requiere AWS CLI configurado)${NC}"
    echo "   1. Configurar AWS CLI:"
    echo "      aws configure"
    echo ""
    echo "   2. Autenticar con ECR:"
    echo "      aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 594671381337.dkr.ecr.us-east-1.amazonaws.com"
    echo ""
    echo "   3. Etiquetar imagen para ECR:"
    echo "      docker tag $LOCAL_IMAGE 594671381337.dkr.ecr.us-east-1.amazonaws.com/$LOCAL_IMAGE"
    echo ""
    echo "   4. Push a ECR:"
    echo "      docker push 594671381337.dkr.ecr.us-east-1.amazonaws.com/$LOCAL_IMAGE"
    echo ""
    echo -e "${YELLOW}Opción 2: Usar imagen local con kind/minikube${NC}"
    echo "   kind load docker-image $LOCAL_IMAGE --name your-cluster"
    echo ""
    echo -e "${YELLOW}Opción 3: Guardar imagen y transferir manualmente${NC}"
    echo "   docker save $LOCAL_IMAGE | gzip > backend-image.tar.gz"
    echo ""
else
    echo -e "${RED}❌ Error construyendo la imagen${NC}"
    exit 1
fi