# Troubleshooting: Error en endpoint /health en EKS

## Descripción del Problema

El backend desplegado en EKS presenta errores al invocar el endpoint `/health`, causando que los health checks de Kubernetes fallen y el pod no se marque como "ready".

## Causa Principal

El backend de la aplicación requiere conectividad a AWS Systems Manager (SSM) Parameter Store durante el arranque. Si esta conexión falla, la aplicación no puede inicializarse completamente, lo que impide que el endpoint `/health` esté disponible.

## Posibles Causas

### 1. Configuración IAM incorrecta
- El rol IAM `DevOpsPlatformBackendRole` no existe
- El rol existe pero no tiene los permisos necesarios para SSM
- La trust policy del rol no está configurada correctamente para EKS

### 2. Configuración IRSA (IAM Roles for Service Accounts) incorrecta
- El OIDC Identity Provider no está configurado en el cluster EKS
- El ServiceAccount no tiene la anotación del rol IAM
- La asociación entre el ServiceAccount y el rol IAM es incorrecta

### 3. Problemas de conectividad AWS
- El cluster EKS no tiene acceso a internet para conectar con AWS APIs
- Reglas de Network Policy o Security Groups bloqueando el tráfico
- Problemas de DNS para resolver endpoints de AWS

### 4. Configuración incorrecta de variables de entorno
- Variables de entorno faltantes o incorrectas en el ConfigMap
- Secrets no configurados correctamente

## Solución Implementada

Se han realizado las siguientes mejoras al código:

### 1. Health Check Resiliente
- El endpoint `/health` ahora funciona independientemente del estado de AWS
- Reporta el estado de la conectividad AWS sin afectar la disponibilidad del endpoint
- La aplicación ya no termina si falla la inicialización de AWS

### 2. Manejo de Errores Mejorado
- Todos los endpoints de la API ahora manejan correctamente cuando AWS no está disponible
- Responden con status 503 (Service Unavailable) cuando AWS no está accesible
- Logs más informativos sobre el estado de la conexión AWS

## Pasos de Diagnóstico

### 1. Ejecutar Script de Verificación

```bash
chmod +x scripts/check-eks-iam-setup.sh
./scripts/check-eks-iam-setup.sh
```

Este script verifica:
- Configuración de AWS CLI
- Existencia del cluster EKS y OIDC provider
- Configuración del rol IAM y sus permisos
- Estado del deployment y pods
- Funcionalidad del health check

### 2. Verificar Logs del Pod

```bash
# Ver pods en estado de error
kubectl get pods -n devops-platform -l app.kubernetes.io/component=backend

# Ver logs del pod
kubectl logs -n devops-platform -l app.kubernetes.io/component=backend

# Ver eventos del pod
kubectl describe pod -n devops-platform -l app.kubernetes.io/component=backend
```

### 3. Probar Health Check Manualmente

```bash
# Port forward al servicio
kubectl port-forward -n devops-platform service/devops-platform-backend 8080:80

# Probar health check
curl http://localhost:8080/health
```

### 4. Verificar Configuración de AWS

```bash
# Desde dentro del pod
kubectl exec -it -n devops-platform deployment/devops-platform-backend -- sh

# Dentro del pod, probar AWS CLI
aws sts get-caller-identity
aws ssm describe-parameters --max-results 1
```

## Configuración Correcta de IAM

### 1. Crear el OIDC Identity Provider (si no existe)

```bash
# Obtener la URL del OIDC issuer
CLUSTER_NAME="devops-platform-cluster"
REGION="us-east-1"
OIDC_ISSUER=$(aws eks describe-cluster --name $CLUSTER_NAME --region $REGION --query 'cluster.identity.oidc.issuer' --output text)

# Crear el OIDC provider
aws iam create-open-id-connect-provider \
    --url $OIDC_ISSUER \
    --client-id-list sts.amazonaws.com
```

### 2. Crear el Rol IAM

```bash
# Crear el rol con la trust policy
aws iam create-role \
    --role-name DevOpsPlatformBackendRole \
    --assume-role-policy-document file://iam-trust-policy.json

# Adjuntar la política de permisos
aws iam put-role-policy \
    --role-name DevOpsPlatformBackendRole \
    --policy-name SSMPolicy \
    --policy-document file://iam-ssm-policy.json
```

### 3. Configurar el ServiceAccount

```bash
# Aplicar la configuración del ServiceAccount
kubectl apply -f k8s/serviceaccount.yaml

# Verificar la anotación del rol IAM
kubectl get serviceaccount devops-platform-backend -n devops-platform -o yaml
```

## Configuración de Networking

### 1. Verificar Security Groups

Asegurar que el cluster EKS y los nodos worker tengan acceso a:
- Internet (para conectar con AWS APIs)
- Endpoints de AWS Systems Manager

### 2. Verificar VPC Endpoints (Opcional)

Para clusters privados, considerar crear VPC endpoints para:
- `com.amazonaws.region.ssm`
- `com.amazonaws.region.ec2`
- `com.amazonaws.region.sts`

## Solución Temporal

Si el problema persiste, puedes desplegar temporalmente con credenciales AWS directas:

### 1. Crear Secret con Credenciales AWS

```bash
kubectl create secret generic aws-credentials \
    --namespace=devops-platform \
    --from-literal=AWS_ACCESS_KEY_ID=YOUR_ACCESS_KEY \
    --from-literal=AWS_SECRET_ACCESS_KEY=YOUR_SECRET_KEY
```

### 2. Descomentar Variables de Entorno en Deployment

En `k8s/backend-deployment.yaml`, descomentar:

```yaml
- name: AWS_ACCESS_KEY_ID
  valueFrom:
    secretKeyRef:
      name: devops-platform-secrets
      key: AWS_ACCESS_KEY_ID
- name: AWS_SECRET_ACCESS_KEY
  valueFrom:
    secretKeyRef:
      name: devops-platform-secrets
      key: AWS_SECRET_ACCESS_KEY
```

## Verificación Final

Después de aplicar las correcciones:

1. Redesplegar la aplicación:
```bash
kubectl rollout restart deployment/devops-platform-backend -n devops-platform
```

2. Verificar el estado:
```bash
kubectl get pods -n devops-platform -l app.kubernetes.io/component=backend
kubectl logs -n devops-platform -l app.kubernetes.io/component=backend
```

3. Probar el health check:
```bash
kubectl port-forward -n devops-platform service/devops-platform-backend 8080:80
curl http://localhost:8080/health
```

## Prevención

Para evitar problemas similares en el futuro:

1. **Monitoreo**: Configurar alertas para el health check del backend
2. **Logging**: Implementar logging estructurado para mejor debugging
3. **Testing**: Probar la configuración IAM antes del despliegue
4. **Documentación**: Mantener documentada la configuración de IAM y permisos

## Contacto y Soporte

Si el problema persiste después de seguir estos pasos, revisar:
- Logs detallados de la aplicación
- Configuración de red del cluster EKS
- Políticas IAM y permisos específicos de la cuenta AWS