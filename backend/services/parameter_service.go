package services

import (
	"fmt"
	"strings"

	"br-devops-platform/backend/models"

	"github.com/aws/aws-sdk-go/aws"
	"github.com/aws/aws-sdk-go/aws/session"
	"github.com/aws/aws-sdk-go/service/ssm"
)

// ParameterService maneja las operaciones con AWS Systems Manager Parameter Store
type ParameterService struct {
	SSMClient *ssm.SSM
	prefix    string
}

// NewParameterService crea una nueva instancia del servicio
func NewParameterService(region, prefix string) (*ParameterService, error) {
	sess, err := session.NewSession(&aws.Config{
		Region: aws.String(region),
	})
	if err != nil {
		return nil, fmt.Errorf("error creating AWS session: %v", err)
	}

	return &ParameterService{
		SSMClient: ssm.New(sess),
		prefix:    prefix,
	}, nil
}

// buildParameterName construye el nombre completo del parámetro
func (s *ParameterService) buildParameterName(environment, project, name string) string {
	return fmt.Sprintf("%s/%s/%s/%s", s.prefix, environment, project, name)
}

// parseParameterName extrae environment, project y name del nombre completo
func (s *ParameterService) parseParameterName(fullName string) (environment, project, name string) {
	// Remove prefix
	withoutPrefix := strings.TrimPrefix(fullName, s.prefix+"/")
	parts := strings.SplitN(withoutPrefix, "/", 3)

	if len(parts) >= 3 {
		return parts[0], parts[1], parts[2]
	}
	return "", "", withoutPrefix
}

// CreateParameter crea un nuevo parámetro
func (s *ParameterService) CreateParameter(req *models.ParameterRequest) error {
	fullName := s.buildParameterName(req.Environment, req.Project, req.Name)

	tags := []*ssm.Tag{
		{Key: aws.String("Environment"), Value: aws.String(req.Environment)},
		{Key: aws.String("Project"), Value: aws.String(req.Project)},
		{Key: aws.String("ManagedBy"), Value: aws.String("DevOps-Platform")},
	}

	// Agregar tags personalizados
	for key, value := range req.Tags {
		tags = append(tags, &ssm.Tag{
			Key:   aws.String(key),
			Value: aws.String(value),
		})
	}

	input := &ssm.PutParameterInput{
		Name:        aws.String(fullName),
		Value:       aws.String(req.Value),
		Type:        aws.String(req.Type),
		Description: aws.String(req.Description),
		Tags:        tags,
		Overwrite:   aws.Bool(false),
	}

	_, err := s.SSMClient.PutParameter(input)
	if err != nil {
		return fmt.Errorf("error creating parameter: %v", err)
	}

	return nil
}

// UpdateParameter actualiza un parámetro existente
func (s *ParameterService) UpdateParameter(req *models.ParameterRequest) error {
	fullName := s.buildParameterName(req.Environment, req.Project, req.Name)

	input := &ssm.PutParameterInput{
		Name:        aws.String(fullName),
		Value:       aws.String(req.Value),
		Type:        aws.String(req.Type),
		Description: aws.String(req.Description),
		Overwrite:   aws.Bool(true),
	}

	_, err := s.SSMClient.PutParameter(input)
	if err != nil {
		return fmt.Errorf("error updating parameter: %v", err)
	}

	// Actualizar tags si existen
	if len(req.Tags) > 0 {
		tags := []*ssm.Tag{
			{Key: aws.String("Environment"), Value: aws.String(req.Environment)},
			{Key: aws.String("Project"), Value: aws.String(req.Project)},
			{Key: aws.String("ManagedBy"), Value: aws.String("DevOps-Platform")},
		}

		for key, value := range req.Tags {
			tags = append(tags, &ssm.Tag{
				Key:   aws.String(key),
				Value: aws.String(value),
			})
		}

		tagInput := &ssm.AddTagsToResourceInput{
			ResourceType: aws.String("Parameter"),
			ResourceId:   aws.String(fullName),
			Tags:         tags,
		}

		_, err = s.SSMClient.AddTagsToResource(tagInput)
		if err != nil {
			return fmt.Errorf("error updating parameter tags: %v", err)
		}
	}

	return nil
}

// GetParameter obtiene un parámetro específico
func (s *ParameterService) GetParameter(environment, project, name string) (*models.Parameter, error) {
	fullName := s.buildParameterName(environment, project, name)

	input := &ssm.GetParameterInput{
		Name:           aws.String(fullName),
		WithDecryption: aws.Bool(true),
	}

	result, err := s.SSMClient.GetParameter(input)
	if err != nil {
		return nil, fmt.Errorf("error getting parameter: %v", err)
	}

	// Obtener tags
	tagsInput := &ssm.ListTagsForResourceInput{
		ResourceType: aws.String("Parameter"),
		ResourceId:   aws.String(fullName),
	}

	tagsResult, err := s.SSMClient.ListTagsForResource(tagsInput)
	if err != nil {
		return nil, fmt.Errorf("error getting parameter tags: %v", err)
	}

	tags := make(map[string]string)
	for _, tag := range tagsResult.TagList {
		tags[*tag.Key] = *tag.Value
	}

	env, proj, paramName := s.parseParameterName(*result.Parameter.Name)

	parameter := &models.Parameter{
		Name:         paramName,
		Value:        *result.Parameter.Value,
		Type:         *result.Parameter.Type,
		Description:  "", // Description not available in GetParameter response
		Environment:  env,
		Project:      proj,
		Tags:         tags,
		LastModified: *result.Parameter.LastModifiedDate,
		Version:      *result.Parameter.Version,
	}

	return parameter, nil
}

// ListParameters lista parámetros con filtros opcionales
func (s *ParameterService) ListParameters(filter *models.ParameterFilter) ([]*models.Parameter, error) {
	var path string
	if filter.Environment != "" && filter.Project != "" {
		path = fmt.Sprintf("%s/%s/%s/", s.prefix, filter.Environment, filter.Project)
	} else if filter.Environment != "" {
		path = fmt.Sprintf("%s/%s/", s.prefix, filter.Environment)
	} else {
		path = s.prefix + "/"
	}

	input := &ssm.GetParametersByPathInput{
		Path:           aws.String(path),
		Recursive:      aws.Bool(true),
		WithDecryption: aws.Bool(true),
		MaxResults:     aws.Int64(10), // AWS SSM límite máximo permitido
	}

	var parameters []*models.Parameter
	err := s.SSMClient.GetParametersByPathPages(input, func(page *ssm.GetParametersByPathOutput, lastPage bool) bool {
		for _, param := range page.Parameters {
			env, proj, name := s.parseParameterName(*param.Name)

			// Filtrar por nombre si se especifica
			if filter.Name != "" && !strings.Contains(strings.ToLower(name), strings.ToLower(filter.Name)) {
				continue
			}

			parameter := &models.Parameter{
				Name:         name,
				Value:        *param.Value,
				Type:         *param.Type,
				Description:  "", // Description not available in GetParametersByPath response
				Environment:  env,
				Project:      proj,
				Tags:         make(map[string]string),
				LastModified: *param.LastModifiedDate,
				Version:      *param.Version,
			}

			parameters = append(parameters, parameter)
		}
		return !lastPage
	})

	if err != nil {
		return nil, fmt.Errorf("error listing parameters: %v", err)
	}

	return parameters, nil
}

// DeleteParameter elimina un parámetro
func (s *ParameterService) DeleteParameter(environment, project, name string) error {
	fullName := s.buildParameterName(environment, project, name)

	input := &ssm.DeleteParameterInput{
		Name: aws.String(fullName),
	}

	_, err := s.SSMClient.DeleteParameter(input)
	if err != nil {
		return fmt.Errorf("error deleting parameter: %v", err)
	}

	return nil
}

// GetParameterHistory obtiene el historial de un parámetro
func (s *ParameterService) GetParameterHistory(environment, project, name string) ([]*models.Parameter, error) {
	fullName := s.buildParameterName(environment, project, name)

	input := &ssm.GetParameterHistoryInput{
		Name:           aws.String(fullName),
		WithDecryption: aws.Bool(true),
		MaxResults:     aws.Int64(10), // AWS SSM límite máximo permitido
	}

	result, err := s.SSMClient.GetParameterHistory(input)
	if err != nil {
		return nil, fmt.Errorf("error getting parameter history: %v", err)
	}

	var history []*models.Parameter
	for _, param := range result.Parameters {
		env, proj, paramName := s.parseParameterName(*param.Name)

		parameter := &models.Parameter{
			Name:         paramName,
			Value:        aws.StringValue(param.Value),
			Type:         *param.Type,
			Description:  "", // Description not available in GetParameterHistory response
			Environment:  env,
			Project:      proj,
			Tags:         make(map[string]string),
			LastModified: *param.LastModifiedDate,
			Version:      *param.Version,
		}

		history = append(history, parameter)
	}

	return history, nil
}
