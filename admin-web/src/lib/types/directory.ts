import type { AuditLogDto } from './admins';

export interface CustomerDirectoryDto {
  user_id: string;
  full_name: string;
  email: string | null;
  phone: string | null;
  status: string;
  account_status: string;
  location: string | null;
  customer_type: 'Individual' | 'Business Client' | 'Organization';
  company_name: string | null;
  trade_license: string | null;
  booking_count: number;
  branch_ids: string[];
  created_at: string;
}

export interface WorkerDirectoryDto {
  worker_profile_id: string;
  user_id: string;
  full_name: string;
  email: string | null;
  phone: string | null;
  branch_id: string | null;
  branch_name: string | null;
  category_id: string | null;
  category_name: string | null;
  title: string;
  location: string;
  expected_rate: number;
  verification_status: string;
  account_status: string;
  rating_average: number;
  total_reviews: number;
  completed_jobs: number;
  is_available: boolean;
  skills: string[];
  created_at: string;
}

export interface VerificationQueueDto {
  verification_id: string;
  worker_profile_id: string;
  worker_user_id: string;
  worker_name: string;
  branch_id: string | null;
  branch_name: string | null;
  document_type: string;
  document_number: string;
  document_file_url: string;
  status: 'Pending' | 'Approved' | 'Rejected';
  reviewed_by: string | null;
  review_notes: string | null;
  reviewed_at: string | null;
  created_at: string;
}

export interface DashboardMetricsDto {
  totalCustomers: number;
  totalWorkers: number;
  verifiedWorkers: number;
  pendingVerifications: number;
  activeBookings: number;
  openDisputes: number;
  completedPaymentsVolume: number;
  pendingFinancialApprovals: number;
  openSecurityIncidents: number;
  branchBreakdown: Array<{
    branch_id: string;
    code: string;
    name: string;
    activeBookings: number;
    workersCount: number;
    volumeBdt: number;
  }>;
  recentAuditLogs: AuditLogDto[];
}

export interface GlobalSearchResultDto {
  type: 'customer' | 'worker' | 'booking' | 'branch';
  id: string;
  title: string;
  subtitle: string;
  href: string;
}
