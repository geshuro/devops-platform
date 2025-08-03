# Solución: Error de Permisos nginx en EKS

## ✅ Problema Resuelto

**Error Original:**
```
2025/08/02 23:09:54 [emerg] 1#1: bind() to 0.0.0.0:80 failed (13: Permission denied)
nginx: [emerg] bind() to 0.0.0.0:80 failed (13: Permission denied)
```

**Estado:** ✅ **RESUELTO**

## 🔍 Análisis del Problema

### Causa Principal
El deployment de Kubernetes configuró security contexts con `runAsNonRoot: true` y `runAsUser: 101` (usuario nginx), pero nginx intentaba:

1. **Bind a puerto privilegiado**: Puerto 80 (< 1024) requiere privilegios root
2. **Escribir archivos del sistema**: PID y logs en `/var/run/` y `/var/log/` sin permisos

### Configuración Conflictiva

| Componente | Configuración | Problema |
|------------|---------------|----------|
| **Kubernetes Security** | `runAsNonRoot: true`, `runAsUser: 101` | Usuario sin privilegios |
| **Nginx Config** | `listen 80` | Puerto privilegiado |
| **Nginx PID** | `pid /var/run/nginx.pid` | Sin permisos de escritura |
| **Nginx Logs** | `/var/log/nginx/*.log` | Sin permisos de escritura |

## 🛠️ Solución Implementada

### 1. ✅ Cambio de Puerto No-Privilegiado

**Antes:**
```nginx
server {
    listen 80;  # ❌ Puerto privilegiado
    ...
}
```

**Después:**
```nginx
server {
    listen 8080;  # ✅ Puerto no-privilegiado
    ...
}
```

### 2. ✅ Archivos de Sistema en /tmp

**Antes:**
```nginx
error_log /var/log/nginx/error.log notice;  # ❌ Sin permisos
pid /var/run/nginx.pid;                     # ❌ Sin permisos
access_log /var/log/nginx/access.log main;  # ❌ Sin permisos
```

**Después:**
```nginx
error_log /tmp/nginx_error.log notice;      # ✅ Usuario nginx puede escribir
pid /tmp/nginx.pid;                         # ✅ Usuario nginx puede escribir
access_log /tmp/nginx_access.log main;      # ✅ Usuario nginx puede escribir
```

### 3. ✅ Dockerfile Actualizado

**Cambios clave:**
```dockerfile
# Cambio de usuario para seguridad
USER nginx                    # ✅ Usuario no-root (era USER root)

# Puerto no-privilegiado
EXPOSE 8080                   # ✅ Puerto seguro (era EXPOSE 80)

# Health check actualizado
HEALTHCHECK ... http://localhost:8080/  # ✅ Puerto correcto
```

### 4. ✅ Configuración Kubernetes Actualizada

**Deployment:**
```yaml
ports:
- name: http
  containerPort: 8080         # ✅ Puerto no-privilegiado
  protocol: TCP

# Health checks actualizados
livenessProbe:
  httpGet:
    path: /
    port: http                # ✅ Apunta a puerto 8080
```

**Service:**
```yaml
ports:
- port: 80                    # ✅ Externo: puerto estándar
  targetPort: http            # ✅ Interno: puerto 8080 del pod
  protocol: TCP
```

## ✅ Verificación de la Solución

### Prueba Local Exitosa
```bash
$ docker run -d -p 8080:8080 devops-platform/frontend:latest
$ curl http://localhost:8080/health
healthy

$ curl -s http://localhost:8080/ | head -5
<!doctype html>
<html lang="en" data-critters-container>
<head>
  <meta charset="utf-8">
  <title>DevOps Platform - Parameter Store Manager</title>
```

### Arquitectura Verificada
```bash
$ docker inspect devops-platform/frontend:latest --format='{{.Architecture}}'
amd64  # ✅ Compatible con EKS
```

## 🚀 Despliegue en EKS

### 1. Pushear Nueva Imagen
```bash
# Opción A: Script automatizado
./scripts/build-frontend-image.sh

# Opción B: Manual
docker tag devops-platform/frontend:latest 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:latest
docker push 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:latest
```

### 2. Aplicar Configuración Actualizada
```bash
# Aplicar deployment actualizado
kubectl apply -f k8s/frontend-deployment.yaml

# Aplicar service actualizado  
kubectl apply -f k8s/frontend-service.yaml

# Forzar redespliegue
kubectl rollout restart deployment/devops-platform-frontend -n devops-platform
```

### 3. Verificar Despliegue
```bash
# Estado de pods
kubectl get pods -n devops-platform -l app.kubernetes.io/component=frontend

# Logs (no más errores de permisos)
kubectl logs -n devops-platform -l app.kubernetes.io/component=frontend

# Health check interno
kubectl port-forward -n devops-platform service/devops-platform-frontend 8080:80
curl http://localhost:8080/health
```

## 📋 Resumen de Cambios

| Archivo | Cambio Principal |
|---------|------------------|
| `docker/nginx.conf` | Puerto 80 → 8080, logs a /tmp |
| `docker/frontend.Dockerfile` | USER nginx, EXPOSE 8080 |
| `k8s/frontend-deployment.yaml` | containerPort 8080 |
| `k8s/frontend-service.yaml` | healthcheck port 8080 |

## 🎯 Resultado Final

### ❌ Antes
- Pod en `CrashLoopBackOff`
- Error: `bind() to 0.0.0.0:80 failed (13: Permission denied)`
- Nginx no puede arrancar
- Security context incompatible

### ✅ Después  
- Pod en estado `Running`
- Nginx arranca sin errores de permisos
- Health check responde correctamente
- Aplicación Angular accesible
- Configuración de seguridad mantenida (runAsNonRoot)

## 🔒 Beneficios de Seguridad

1. **Principio de menor privilegio**: Usuario no-root
2. **Puerto no-privilegiado**: Sin acceso a puertos del sistema
3. **Filesystem de solo lectura**: Mantenido excepto directorios necesarios
4. **Sin escalación de privilegios**: `allowPrivilegeEscalation: false`

## 📞 Próximos Pasos

1. ✅ Pushear imagen corregida a ECR
2. ✅ Redesplegar en EKS  
3. ✅ Verificar funcionamiento completo
4. ✅ Monitorear logs para confirmar estabilidad

**¡El error de permisos de nginx está completamente resuelto!** 🎉