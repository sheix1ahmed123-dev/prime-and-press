# Module 22 - Feedback and Reviews

## Purpose

Capture guest feedback, measure satisfaction and manage
customer complaints through traceable workflows.

## Users

- Authorized restaurant managers
- Customer service staff
- Authorized quality management staff
- Customers through separately secured survey channels

## Features

- Versioned survey templates and questions
- Configurable rating scales
- Survey responses linked to eligible orders
- Complaint categories and priorities
- Complaint assignment and SLA tracking
- Resolution records and immutable status history
- Deterministic rating analytics
- Configurable external review links

## Dependencies

- Organization and branches
- CRM customer records
- Selling orders
- Staff identity and authorization
- Audit and notification infrastructure

## Security and business rules

- Company and branch scope is mandatory.
- Customer identity must not be exposed unnecessarily.
- Anonymous feedback must remain distinguishable.
- Ratings must satisfy the configured scale.
- Survey versions must preserve historical meaning.
- Complaint deadlines must follow approved SLA rules.
- Complaint resolution requires traceable evidence.
- Duplicate submissions must be controlled.
- External review links must be validated.
- Analytics must not use AI or machine learning.

## Verification

- Rating boundary validation
- Survey version consistency
- Company and branch isolation
- Complaint lifecycle and SLA correctness
- Duplicate submission prevention
- Unauthorized access rejection
- Historical record preservation

## Delivery status

Specification approved.
Database, API, frontend and operational verification pending.
