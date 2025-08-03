#!/bin/bash
# Script para construir todas las imágenes del proyecto con la arquitectura correcta

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variables
BUILD_LOCAL_ONLY="${1:-false}"
TAG="${2:-latest}"

echo -e "${BLUE}🚀 Construyendo todas las imágenes de DevOps Platform${NC}"
echo "====================================================="
echo -e "Modo: ${YELLOW}${BUILD_LOCAL_ONLY}${NC} (true = solo local, false = push a ECR)"
echo -e "Tag: ${YELLOW}${TAG}${NC}"
echo -e "Plataforma: ${YELLOW}linux/amd64${NC} (compatible con EKS)"
echo ""

# Función para mostrar progreso
show_progress() {
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE} $1 ${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# Construir Backend
show_progress "🔧 CONSTRUYENDO BACKEND"
if [ "$BUILD_LOCAL_ONLY" = "true" ]; then
    ./scripts/build-local-backend.sh $TAG
else
    ./scripts/build-backend-image.sh $TAG
fi

if [ $? -ne 0 ]; then
    echo -e "${RED}❌ Error construyendo backend${NC}"
    exit 1
fi

echo ""

# Construir Frontend  
show_progress "🌐 CONSTRUYENDO FRONTEND"
if [ "$BUILD_LOCAL_ONLY" = "true" ]; then
    ./scripts/build-local-frontend.sh $TAG
else
    ./scripts/build-frontend-image.sh $TAG
fi

if [ $? -ne 0 ]; then
    echo -e "${RED}❌ Error construyendo frontend${NC}"
    exit 1
fi

# Resumen final
show_progress "✅ CONSTRUCCIÓN COMPLETADA"

echo -e "${GREEN}✅ Todas las imágenes construidas exitosamente!${NC}"
echo ""
echo -e "${YELLOW}📋 Resumen:${NC}"

if [ "$BUILD_LOCAL_ONLY" = "true" ]; then
    echo -e "   🔧 Backend:  devops-platform/backend:$TAG (amd64)"
    echo -e "   🌐 Frontend: devops-platform/frontend:$TAG (amd64)"
    echo ""
    echo -e "${YELLOW}📝 Para pushear a ECR:${NC}"
    echo "   ./scripts/build-all-images.sh false $TAG"
else
    echo -e "   🔧 Backend:  594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:$TAG"
    echo -e "   🌐 Frontend: 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:$TAG"
    echo ""
    echo -e "${YELLOW}📝 Para redesplegar en EKS:${NC}"
    echo "   kubectl rollout restart deployment/devops-platform-backend -n devops-platform"
    echo "   kubectl rollout restart deployment/devops-platform-frontend -n devops-platform"
    echo ""
    echo -e "${YELLOW}📋 Verificar despliegue:${NC}"
    echo "   kubectl get pods -n devops-platform"
    echo "   kubectl logs -n devops-platform -l app.kubernetes.io/component=backend"
    echo "   kubectl logs -n devops-platform -l app.kubernetes.io/component=frontend"
fi

echo ""
echo -e "${GREEN}🎉 ¡Listo! No más errores 'exec format error'${NC}"