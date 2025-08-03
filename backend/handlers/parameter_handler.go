package handlers

import (
	"fmt"
	"net/http"
	"strconv"
	"strings"

	"br-devops-platform/backend/models"
	"br-devops-platform/backend/services"

	"github.com/aws/aws-sdk-go/aws"
	"github.com/aws/aws-sdk-go/service/ssm"
	"github.com/gin-gonic/gin"
)

// ParameterHandler maneja las rutas relacionadas con parámetros
type ParameterHandler struct {
	parameterService *services.ParameterService
}

// NewParameterHandler crea una nueva instancia del handler
func NewParameterHandler(parameterService *services.ParameterService) *ParameterHandler {
	return &ParameterHandler{
		parameterService: parameterService,
	}
}

// CreateParameter crea un nuevo parámetro
func (h *ParameterHandler) CreateParameter(c *gin.Context) {
	if h.parameterService == nil {
		c.JSON(http.StatusServiceUnavailable, models.APIResponse{
			Success: false,
			Error:   "AWS service is not available",
		})
		return
	}

	var req models.ParameterRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, models.APIResponse{
			Success: false,
			Error:   "Invalid request format: " + err.Error(),
		})
		return
	}

	// Validar tipo de parámetro
	validTypes := []string{"String", "StringList", "SecureString"}
	isValidType := false
	for _, validType := range validTypes {
		if req.Type == validType {
			isValidType = true
			break
		}
	}
	if !isValidType {
		c.JSON(http.StatusBadRequest, models.APIResponse{
			Success: false,
			Error:   "Invalid parameter type. Must be String, StringList, or SecureString",
		})
		return
	}

	// Validar entorno
	validEnvironments := []string{"dev", "qas", "prd"}
	isValidEnv := false
	for _, validEnv := range validEnvironments {
		if req.Environment == validEnv {
			isValidEnv = true
			break
		}
	}
	if !isValidEnv {
		c.JSON(http.StatusBadRequest, models.APIResponse{
			Success: false,
			Error:   "Invalid environment. Must be dev, qas, or prd",
		})
		return
	}

	err := h.parameterService.CreateParameter(&req)
	if err != nil {
		if strings.Contains(err.Error(), "ParameterAlreadyExists") {
			c.JSON(http.StatusConflict, models.APIResponse{
				Success: false,
				Error:   "Parameter already exists",
			})
			return
		}
		c.JSON(http.StatusInternalServerError, models.APIResponse{
			Success: false,
			Error:   err.Error(),
		})
		return
	}

	c.JSON(http.StatusCreated, models.APIResponse{
		Success: true,
		Message: "Parameter created successfully",
	})
}

// UpdateParameter actualiza un parámetro existente
func (h *ParameterHandler) UpdateParameter(c *gin.Context) {
	if h.parameterService == nil {
		c.JSON(http.StatusServiceUnavailable, models.APIResponse{
			Success: false,
			Error:   "AWS service is not available",
		})
		return
	}

	var req models.ParameterRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, models.APIResponse{
			Success: false,
			Error:   "Invalid request format: " + err.Error(),
		})
		return
	}

	// Obtener parámetros de la URL
	environment := c.Param("environment")
	project := c.Param("project")
	name := c.Param("name")

	// Sobrescribir con los valores de la URL
	req.Environment = environment
	req.Project = project
	req.Name = name

	err := h.parameterService.UpdateParameter(&req)
	if err != nil {
		if strings.Contains(err.Error(), "ParameterNotFound") {
			c.JSON(http.StatusNotFound, models.APIResponse{
				Success: false,
				Error:   "Parameter not found",
			})
			return
		}
		c.JSON(http.StatusInternalServerError, models.APIResponse{
			Success: false,
			Error:   err.Error(),
		})
		return
	}

	c.JSON(http.StatusOK, models.APIResponse{
		Success: true,
		Message: "Parameter updated successfully",
	})
}

// GetParameter obtiene un parámetro específico
func (h *ParameterHandler) GetParameter(c *gin.Context) {
	if h.parameterService == nil {
		c.JSON(http.StatusServiceUnavailable, models.APIResponse{
			Success: false,
			Error:   "AWS service is not available",
		})
		return
	}

	environment := c.Param("environment")
	project := c.Param("project")
	name := c.Param("name")

	parameter, err := h.parameterService.GetParameter(environment, project, name)
	if err != nil {
		if strings.Contains(err.Error(), "ParameterNotFound") {
			c.JSON(http.StatusNotFound, models.APIResponse{
				Success: false,
				Error:   "Parameter not found",
			})
			return
		}
		c.JSON(http.StatusInternalServerError, models.APIResponse{
			Success: false,
			Error:   err.Error(),
		})
		return
	}

	c.JSON(http.StatusOK, models.APIResponse{
		Success: true,
		Data:    parameter,
	})
}

// ListParameters lista parámetros con filtros opcionales
func (h *ParameterHandler) ListParameters(c *gin.Context) {
	if h.parameterService == nil {
		c.JSON(http.StatusServiceUnavailable, models.APIResponse{
			Success: false,
			Error:   "AWS service is not available",
		})
		return
	}

	var filter models.ParameterFilter
	if err := c.ShouldBindQuery(&filter); err != nil {
		c.JSON(http.StatusBadRequest, models.APIResponse{
			Success: false,
			Error:   "Invalid query parameters: " + err.Error(),
		})
		return
	}

	parameters, err := h.parameterService.ListParameters(&filter)
	if err != nil {
		c.JSON(http.StatusInternalServerError, models.APIResponse{
			Success: false,
			Error:   err.Error(),
		})
		return
	}

	// Obtener parámetros de paginación
	page := getIntQuery(c, "page", 1)
	pageSize := getIntQuery(c, "pageSize", 20)

	// Aplicar paginación
	total := len(parameters)
	start := (page - 1) * pageSize
	end := start + pageSize

	if start > total {
		start = total
	}
	if end > total {
		end = total
	}

	paginatedParameters := parameters[start:end]
	totalPages := (total + pageSize - 1) / pageSize

	response := models.PaginatedResponse{
		Data:       paginatedParameters,
		Total:      total,
		Page:       page,
		PageSize:   pageSize,
		TotalPages: totalPages,
	}

	c.JSON(http.StatusOK, models.APIResponse{
		Success: true,
		Data:    response,
	})
}

// DeleteParameter elimina un parámetro
func (h *ParameterHandler) DeleteParameter(c *gin.Context) {
	if h.parameterService == nil {
		c.JSON(http.StatusServiceUnavailable, models.APIResponse{
			Success: false,
			Error:   "AWS service is not available",
		})
		return
	}

	environment := c.Param("environment")
	project := c.Param("project")
	name := c.Param("name")

	err := h.parameterService.DeleteParameter(environment, project, name)
	if err != nil {
		if strings.Contains(err.Error(), "ParameterNotFound") {
			c.JSON(http.StatusNotFound, models.APIResponse{
				Success: false,
				Error:   "Parameter not found",
			})
			return
		}
		c.JSON(http.StatusInternalServerError, models.APIResponse{
			Success: false,
			Error:   err.Error(),
		})
		return
	}

	c.JSON(http.StatusOK, models.APIResponse{
		Success: true,
		Message: "Parameter deleted successfully",
	})
}

// GetParameterHistory obtiene el historial de un parámetro
func (h *ParameterHandler) GetParameterHistory(c *gin.Context) {
	if h.parameterService == nil {
		c.JSON(http.StatusServiceUnavailable, models.APIResponse{
			Success: false,
			Error:   "AWS service is not available",
		})
		return
	}

	environment := c.Param("environment")
	project := c.Param("project")
	name := c.Param("name")

	history, err := h.parameterService.GetParameterHistory(environment, project, name)
	if err != nil {
		if strings.Contains(err.Error(), "ParameterNotFound") {
			c.JSON(http.StatusNotFound, models.APIResponse{
				Success: false,
				Error:   "Parameter not found",
			})
			return
		}
		c.JSON(http.StatusInternalServerError, models.APIResponse{
			Success: false,
			Error:   err.Error(),
		})
		return
	}

	c.JSON(http.StatusOK, models.APIResponse{
		Success: true,
		Data:    history,
	})
}

// HealthCheck endpoint para verificar el estado del servicio
func (h *ParameterHandler) HealthCheck(c *gin.Context) {
	// Verificar el estado del servicio AWS SSM (opcional)
	awsStatus := "healthy"
	if h.parameterService != nil {
		// Intentar una operación simple de AWS para verificar conectividad
		_, err := h.parameterService.SSMClient.DescribeParameters(&ssm.DescribeParametersInput{
			MaxResults: aws.Int64(1),
		})
		if err != nil {
			awsStatus = fmt.Sprintf("aws_error: %v", err)
		}
	} else {
		awsStatus = "service_not_initialized"
	}

	c.JSON(http.StatusOK, models.APIResponse{
		Success: true,
		Message: "Service is healthy",
		Data: gin.H{
			"service":    "br-devops-platform-backend",
			"version":    "1.0.0",
			"aws_status": awsStatus,
		},
	})
}

// getIntQuery obtiene un parámetro de query como entero con valor por defecto
func getIntQuery(c *gin.Context, key string, defaultValue int) int {
	if value := c.Query(key); value != "" {
		if intValue, err := strconv.Atoi(value); err == nil {
			return intValue
		}
	}
	return defaultValue
}
