# Module 27 - Asset and Maintenance

## Purpose

Maintain an equipment register and manage preventive
maintenance, repairs, warranties and service contracts.

## Users

- Authorized maintenance staff
- Restaurant managers
- Procurement staff
- Authorized finance staff

## Features

- Asset categories and unique asset identifiers
- Asset locations and lifecycle status
- Preventive maintenance schedules
- Maintenance work orders and repair tickets
- Assignment and completion records
- Immutable maintenance history
- Warranty records and expiry tracking
- Annual maintenance contracts
- Currency-aware maintenance costs
- Upcoming and overdue maintenance reporting

## Dependencies

- Organization and branches
- Employees and staff identity
- Vendor and procurement records
- Finance and accounting
- Authorization and audit infrastructure

## Security and business rules

- Company and branch scope is mandatory.
- Asset identifiers must be unique within their defined scope.
- Asset retirement requires authorized approval.
- Maintenance intervals must be positive.
- Warranty and contract date ranges must be valid.
- Maintenance costs use integer minor currency units.
- Currency codes must accompany monetary amounts.
- Financial posting must use existing finance workflows.
- Duplicate financial posting must be prevented.
- Historical service records must remain traceable.
- Asset status does not independently authorize stock changes.

## Verification

- Asset identifier uniqueness
- Maintenance schedule validation
- Warranty and contract date validation
- Monetary precision
- Repair lifecycle integrity
- Company and branch isolation
- Unauthorized access rejection

## Delivery status

Specification approved.
Database, API, frontend and operational verification pending.
