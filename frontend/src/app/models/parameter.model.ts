export interface Parameter {
  name: string;
  value: string;
  type: 'String' | 'StringList' | 'SecureString';
  description: string;
  environment: 'dev' | 'qas' | 'prd';
  project: string;
  tags: { [key: string]: string };
  lastModified: Date;
  version: number;
}

export interface ParameterRequest {
  name: string;
  value: string;
  type: 'String' | 'StringList' | 'SecureString';
  description: string;
  environment: 'dev' | 'qas' | 'prd';
  project: string;
  tags?: { [key: string]: string };
}

export interface ParameterFilter {
  environment?: string;
  project?: string;
  name?: string;
}

export interface APIResponse<T = any> {
  success: boolean;
  message?: string;
  data?: T;
  error?: string;
}

export interface PaginatedResponse<T = any> {
  data: T[];
  total: number;
  page: number;
  pageSize: number;
  totalPages: number;
}

export const ENVIRONMENTS = ['dev', 'qas', 'prd'] as const;
export const PARAMETER_TYPES = ['String', 'StringList', 'SecureString'] as const;