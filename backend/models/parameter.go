package models

import "time"

// Parameter representa un parámetro en AWS Systems Manager Parameter Store
type Parameter struct {
	Name         string            `json:"name"`
	Value        string            `json:"value"`
	Type         string            `json:"type"` // String, StringList, SecureString
	Description  string            `json:"description"`
	Environment  string            `json:"environment"` // dev, qas, prd
	Project      string            `json:"project"`
	Tags         map[string]string `json:"tags"`
	LastModified time.Time         `json:"lastModified"`
	Version      int64             `json:"version"`
}

// ParameterRequest representa la estructura para crear/actualizar parámetros
type ParameterRequest struct {
	Name        string            `json:"name" binding:"required"`
	Value       string            `json:"value" binding:"required"`
	Type        string            `json:"type" binding:"required"`
	Description string            `json:"description"`
	Environment string            `json:"environment" binding:"required"`
	Project     string            `json:"project" binding:"required"`
	Tags        map[string]string `json:"tags"`
}

// ParameterFilter representa los filtros para buscar parámetros
type ParameterFilter struct {
	Environment string `json:"environment" form:"environment"`
	Project     string `json:"project" form:"project"`
	Name        string `json:"name" form:"name"`
}

// APIResponse representa una respuesta estándar de la API
type APIResponse struct {
	Success bool        `json:"success"`
	Message string      `json:"message"`
	Data    interface{} `json:"data,omitempty"`
	Error   string      `json:"error,omitempty"`
}

// PaginatedResponse representa una respuesta paginada
type PaginatedResponse struct {
	Data       interface{} `json:"data"`
	Total      int         `json:"total"`
	Page       int         `json:"page"`
	PageSize   int         `json:"pageSize"`
	TotalPages int         `json:"totalPages"`
}
