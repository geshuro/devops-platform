# Solución: Error "couldn't find key FRONTEND_URL in ConfigMap"

## ✅ Problema Resuelto

**Error Original:**
```
Error: couldn't find key FRONTEND_URL in ConfigMap devops-platform/devops-platform-config
```

**Causa:** El backend deployment intentaba leer la variable `FRONTEND_URL` del ConfigMap, pero esta clave fue eliminada cuando se migró a la configuración CORS flexible con `ALLOWED_ORIGINS`.

## 🔍 Análisis del Problema

### Migración de Configuración CORS

**Cambio realizado anteriormente:**
- ❌ **Antes**: `FRONTEND_URL: "http://devops-platform-frontend"` (origen único)
- ✅ **Después**: `ALLOWED_ORIGINS: "http://localhost:4200,http://devops-platform-frontend,..."` (múltiples orígenes)

### Archivos que Requerían Actualización

1. **ConfigMap**: Ya actualizado ✅
2. **Backend Deployment**: ❌ Aún referenciaba `FRONTEND_URL`
3. **Deploy-all.yaml**: ❌ Tenía `FRONTEND_URL` en ConfigMap
4. **Docker-compose.yml**: ❌ Para desarrollo local

## 🛠️ Correcciones Aplicadas

### 1. ✅ Backend Deployment

**Archivo:** `k8s/backend-deployment.yaml`

**Antes:**
```yaml
- name: FRONTEND_URL
  valueFrom:
    configMapKeyRef:
      name: devops-platform-config
      key: FRONTEND_URL  # ❌ Esta clave no existe
```

**Después:**
```yaml
- name: ALLOWED_ORIGINS
  valueFrom:
    configMapKeyRef:
      name: devops-platform-config
      key: ALLOWED_ORIGINS  # ✅ Clave correcta
```

### 2. ✅ Deploy-All YAML

**Archivo:** `k8s/deploy-all.yaml`

**Antes:**
```yaml
FRONTEND_URL: "http://devops-platform-frontend"
```

**Después:**
```yaml
# CORS configuration - Multiple allowed origins separated by commas
ALLOWED_ORIGINS: "http://localhost:4200,http://devops-platform-frontend,http://devops-platform-frontend:80,http://devops-platform-frontend-external,https://devops-platform.yourdomain.com,http://*.elb.us-east-1.amazonaws.com,https://*.elb.us-east-1.amazonaws.com"
```

### 3. ✅ Docker Compose

**Archivo:** `docker-compose.yml`

**Antes:**
```yaml
- FRONTEND_URL=http://localhost:4200
```

**Después:**
```yaml
- ALLOWED_ORIGINS=http://localhost:4200,http://localhost:3000
```

## 🎯 Verificación de la Solución

### ConfigMap Consistente
```yaml
# k8s/configmap.yaml
ALLOWED_ORIGINS: "http://localhost:4200,http://devops-platform-frontend,..."

# k8s/deploy-all.yaml  
ALLOWED_ORIGINS: "http://localhost:4200,http://devops-platform-frontend,..."
```

### Variables de Entorno Correctas
```yaml
# k8s/backend-deployment.yaml
- name: ALLOWED_ORIGINS
  valueFrom:
    configMapKeyRef:
      key: ALLOWED_ORIGINS  # ✅ Existe en ConfigMap
```

### Backend Code Compatible
```go
// backend/config/config.go
AllowedOrigins: getEnvAsStringArray("ALLOWED_ORIGINS", []string{"http://localhost:4200"})
```

## 🚀 Pasos para Aplicar la Corrección

### 1. Aplicar ConfigMap Actualizado
```bash
kubectl apply -f k8s/configmap.yaml
```

### 2. Aplicar Backend Deployment Corregido
```bash
kubectl apply -f k8s/backend-deployment.yaml
```

### 3. Forzar Redespliegue (si es necesario)
```bash
kubectl rollout restart deployment/devops-platform-backend -n devops-platform
```

### 4. Verificar que No Hay Errores
```bash
# Ver logs del backend
kubectl logs -n devops-platform -l app.kubernetes.io/component=backend

# Debería mostrar:
# "Starting server on port 8080"
# "Allowed CORS Origins: [http://localhost:4200 ...]"
# Sin errores de ConfigMap
```

## 🔧 Uso de Deploy-All

Si usas el archivo `deploy-all.yaml`:

```bash
# Aplicar toda la configuración de una vez
kubectl apply -f k8s/deploy-all.yaml

# Verificar deployment
kubectl get pods -n devops-platform
```

## 📋 Resumen de Archivos Corregidos

| Archivo | Cambio | Estado |
|---------|--------|--------|
| `k8s/configmap.yaml` | ✅ Ya tenía `ALLOWED_ORIGINS` | Correcto |
| `k8s/backend-deployment.yaml` | ✅ `FRONTEND_URL` → `ALLOWED_ORIGINS` | Corregido |
| `k8s/deploy-all.yaml` | ✅ ConfigMap actualizado | Corregido |
| `docker-compose.yml` | ✅ Variable de desarrollo | Corregido |
| `backend/config/config.go` | ✅ Ya usaba `ALLOWED_ORIGINS` | Correcto |

## 🎉 Resultado Final

### ❌ Antes
- Error: `couldn't find key FRONTEND_URL in ConfigMap`
- Backend no podía arrancar
- Inconsistencia entre ConfigMap y Deployment

### ✅ Después  
- Backend arranca sin errores de ConfigMap
- CORS configurado correctamente con múltiples orígenes
- Configuración consistente en todos los archivos
- Compatible con desarrollo local y producción

## 🛡️ Prevención de Errores Similares

### Checklist al Cambiar Variables de Entorno:

1. ✅ Actualizar ConfigMap (`k8s/configmap.yaml`)
2. ✅ Actualizar Deployment específico (`k8s/backend-deployment.yaml`)
3. ✅ Actualizar Deploy-all (`k8s/deploy-all.yaml`)
4. ✅ Actualizar Docker Compose (`docker-compose.yml`)
5. ✅ Verificar que el código usa la nueva variable

### Comando de Verificación:
```bash
# Buscar referencias a variables obsoletas
grep -r "FRONTEND_URL" k8s/ docker-compose.yml || echo "✅ No references found"
```

**¡Error de ConfigMap completamente resuelto!** 🎉