-- =============================================================================
-- Awesome Job Board — V2 reference data (Job Tag Options from the brief)
-- =============================================================================

INSERT INTO job_categories (id, code, label, sort_order) VALUES
  (1,  'engineering',     'Engineering',      1),
  (2,  'sales',           'Sales',            2),
  (3,  'marketing',       'Marketing',        3),
  (4,  'design',          'Design',           4),
  (5,  'operations',      'Operations',       5),
  (6,  'finance',         'Finance',          6),
  (7,  'hr',              'HR',               7),
  (8,  'bpo-outsourcing', 'BPO/Outsourcing',  8),
  (9,  'healthcare',      'Healthcare',       9),
  (10, 'education',       'Education',       10),
  (11, 'hospitality',     'Hospitality',     11),
  (12, 'other',           'Other',           12);

INSERT INTO job_types (id, code, label, sort_order) VALUES
  (1, 'full-time',  'Full-time',  1),
  (2, 'part-time',  'Part-time',  2),
  (3, 'contract',   'Contract',   3),
  (4, 'internship', 'Internship', 4),
  (5, 'temporary',  'Temporary',  5);

INSERT INTO job_levels (id, code, label, sort_order) VALUES
  (1, 'internship', 'Internship', 1),
  (2, 'junior',     'Junior',     2),
  (3, 'mid-level',  'Mid-level',  3),
  (4, 'senior',     'Senior',     4),
  (5, 'lead',       'Lead',       5),
  (6, 'executive',  'Executive',  6);
