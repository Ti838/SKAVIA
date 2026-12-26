export interface BookingQuoteHistoryItem {
  quote_id: string;
  proposer_role: string;
  amount_bdt: number;
  status: string;
  breakdown: string | null;
  terms: string | null;
  created_at: string;
}

export interface BookingListItem {
  service_request_id: string;
  requirement_id: string | null;
  branch_id: string | null;
  branch_name: string | null;
  client_id: string;
  client_name: string;
  worker_profile_id: string;
  worker_name: string;
  status: string;
  scheduled_at: string | null;
  agreed_price: number;
  estimated_price?: number | null;
  negotiation_status?: string | null;
  agreed_price_accepted_at?: string | null;
  accepted_quote_id?: string | null;
  quotes?: BookingQuoteHistoryItem[];
  service_notes: string | null;
  cancellation_reason: string | null;
  created_at: string;
}

export interface ProjectSummaryItem {
  project_id: string;
  client_id: string;
  client_name: string;
  branch_id: string | null;
  branch_name: string | null;
  title: string;
  description: string | null;
  status: string;
  deadline: string | null;
  total_budget: number;
  teams: Array<{
    team_id: string;
    name: string;
    status: string;
    members: Array<{
      team_member_id: string;
      worker_profile_id: string;
      worker_name: string;
      role_in_team: string;
      is_team_leader: boolean;
      allocation_type?: 'PERCENTAGE' | 'FIXED_AMOUNT';
      allocation_value?: number;
    }>;
  }>;
  tasks: Array<{
    task_id: string;
    title: string;
    status: string;
    priority: string;
    deadline: string | null;
  }>;
}

export interface DisputeItem {
  dispute_id: string;
  complaint_id: string;
  branch_id: string | null;
  branch_name: string | null;
  filed_by: string;
  filed_by_name: string;
  service_request_id: string | null;
  category: string;
  complaint_description: string;
  assigned_admin_id: string | null;
  status: string;
  resolution: string | null;
  resolved_at: string | null;
  created_at: string;
  notes: Array<{
    note_id: string;
    author_id: string;
    note_type: string;
    content: string;
    created_at: string;
  }>;
}

export interface ServiceTaxonomyItem {
  categories: Array<{
    category_id: string;
    branch_id: string | null;
    branch_name: string | null;
    name: string;
    slug: string;
    icon_name: string;
    is_active: boolean;
  }>;
  services: Array<{
    service_id: string;
    category_id: string;
    name: string;
    description: string | null;
    base_price: number;
    is_published: boolean;
    is_price_public: boolean;
  }>;
  skills: Array<{
    skill_id: string;
    category_id: string | null;
    service_id: string | null;
    name: string;
  }>;
}

export interface SupportTicketItem {
  ticket_id: string;
  ticket_number: string;
  requester_id: string;
  requester_name: string;
  requester_email: string | null;
  requester_role: string;
  category: string;
  priority: string;
  subject: string;
  description: string;
  attachment_urls: string[];
  status: string;
  assigned_to: string | null;
  assigned_to_name: string | null;
  branch_id: string | null;
  service_request_id: string | null;
  project_id: string | null;
  escalated_to_admin: boolean;
  first_response_at: string | null;
  resolved_at: string | null;
  closed_at: string | null;
  reopened_count: number;
  archived_at: string | null;
  archived_by: string | null;
  created_at: string;
  updated_at: string;
  messages: Array<{
    message_id: string;
    sender_id: string;
    sender_role: string;
    is_internal_note: boolean;
    body: string;
    attachment_urls: string[];
    created_at: string;
  }>;
}

export interface ContactInquiryItem {
  inquiry_id: string;
  name: string;
  contact: string;
  inquiry_type: string;
  branch_code: string;
  message: string;
  status: string;
  created_at: string;
}
