#!/bin/bash

# Script para construir y subir las imágenes Docker a ECR
# Uso: ./scripts/build-and-push.sh [tag]

set -e

# Configuración
AWS_ACCOUNT_ID="594671381337"
AWS_REGION="us-east-1"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
TAG=${1:-latest}

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🚀 Building and pushing DevOps Platform images...${NC}"

# Verificar que estamos en el directorio correcto
if [ ! -f "docker-compose.yml" ]; then
    echo -e "${RED}❌ Error: docker-compose.yml not found. Please run this script from the project root.${NC}"
    exit 1
fi

# Autenticarse con ECR
echo -e "${YELLOW}🔐 Authenticating with ECR...${NC}"
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REGISTRY}

# Crear repositorios ECR si no existen
echo -e "${YELLOW}📦 Creating ECR repositories if they don't exist...${NC}"
aws ecr describe-repositories --repository-names devops-platform/backend --region ${AWS_REGION} 2>/dev/null || \
    aws ecr create-repository --repository-name devops-platform/backend --region ${AWS_REGION}

aws ecr describe-repositories --repository-names devops-platform/frontend --region ${AWS_REGION} 2>/dev/null || \
    aws ecr create-repository --repository-name devops-platform/frontend --region ${AWS_REGION}

# Construir imagen del backend
echo -e "${YELLOW}🏗️  Building backend image...${NC}"
docker build -f docker/backend.Dockerfile -t devops-platform/backend:${TAG} .
docker tag devops-platform/backend:${TAG} ${ECR_REGISTRY}/devops-platform/backend:${TAG}

# Construir imagen del frontend
echo -e "${YELLOW}🏗️  Building frontend image...${NC}"
docker build -f docker/frontend.Dockerfile -t devops-platform/frontend:${TAG} .
docker tag devops-platform/frontend:${TAG} ${ECR_REGISTRY}/devops-platform/frontend:${TAG}

# Subir imágenes
echo -e "${YELLOW}📤 Pushing backend image...${NC}"
docker push ${ECR_REGISTRY}/devops-platform/backend:${TAG}

echo -e "${YELLOW}📤 Pushing frontend image...${NC}"
docker push ${ECR_REGISTRY}/devops-platform/frontend:${TAG}

# Mostrar información de las imágenes
echo -e "${GREEN}✅ Images successfully built and pushed!${NC}"
echo -e "${BLUE}Backend image:${NC} ${ECR_REGISTRY}/devops-platform/backend:${TAG}"
echo -e "${BLUE}Frontend image:${NC} ${ECR_REGISTRY}/devops-platform/frontend:${TAG}"

# Limpiar imágenes locales (opcional)
read -p "Do you want to remove local images? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}🧹 Cleaning up local images...${NC}"
    docker rmi devops-platform/backend:${TAG} ${ECR_REGISTRY}/devops-platform/backend:${TAG} || true
    docker rmi devops-platform/frontend:${TAG} ${ECR_REGISTRY}/devops-platform/frontend:${TAG} || true
    echo -e "${GREEN}✅ Local images cleaned up!${NC}"
fi

echo -e "${GREEN}🎉 Build and push completed successfully!${NC}"