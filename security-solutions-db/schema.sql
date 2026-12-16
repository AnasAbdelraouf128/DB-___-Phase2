-- ============================================================
-- SERVICE REQUEST AND MAINTENANCE RULES
-- Append after the existing triggers.
-- ============================================================

-- A device-specific request must not become inconsistent if its
-- order's site is later changed.
CREATE TRIGGER order_site_locked_when_devices_exist
BEFORE UPDATE OF SiteID ON SALES_ORDER
WHEN NEW.SiteID <> OLD.SiteID
 AND EXISTS (
     SELECT 1
     FROM INSTALLATION AS i
     JOIN INSTALLED_DEVICE AS d
       ON d.InstallationID = i.InstallationID
     WHERE i.OrderID = OLD.OrderID
 )
BEGIN
    SELECT RAISE(ABORT, 'Cannot change an order site after devices are installed');
END;

-- New requests begin Open.
CREATE TRIGGER service_request_starts_open
BEFORE INSERT ON SERVICE_REQUEST
WHEN NEW.RequestStatus <> 'Open'
BEGIN
    SELECT RAISE(ABORT, 'A new service request must start as Open');
END;

-- Request lifecycle: Open -> InProgress -> Resolved,
-- with cancellation allowed from Open or InProgress.
CREATE TRIGGER service_request_status_guard
BEFORE UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> NEW.RequestStatus
 AND NOT (
        (OLD.RequestStatus = 'Open'
         AND NEW.RequestStatus IN ('InProgress', 'Cancelled'))
     OR (OLD.RequestStatus = 'InProgress'
         AND NEW.RequestStatus IN ('Resolved', 'Cancelled'))
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid service request status change');
END;

-- New visits must be Scheduled and belong to an active request.
CREATE TRIGGER maintenance_visit_starts_scheduled
BEFORE INSERT ON MAINTENANCE_VISIT
WHEN NEW.VisitStatus <> 'Scheduled'
  OR NEW.CompletedAt IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, 'A new maintenance visit must start as Scheduled');
END;

CREATE TRIGGER maintenance_visit_requires_active_request
BEFORE INSERT ON MAINTENANCE_VISIT
WHEN (
    SELECT RequestStatus
    FROM SERVICE_REQUEST
    WHERE RequestID = NEW.RequestID
) NOT IN ('Open', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'A visit requires an Open or InProgress request');
END;

CREATE TRIGGER maintenance_visit_update_requires_active_request
BEFORE UPDATE OF RequestID, ScheduledAt ON MAINTENANCE_VISIT
WHEN (
    SELECT RequestStatus
    FROM SERVICE_REQUEST
    WHERE RequestID = NEW.RequestID
) NOT IN ('Open', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'A visit requires an Open or InProgress request');
END;

-- Visit lifecycle: Scheduled -> InProgress -> Completed.
-- A Scheduled visit may also be Cancelled.
CREATE TRIGGER maintenance_visit_status_guard
BEFORE UPDATE OF VisitStatus ON MAINTENANCE_VISIT
WHEN OLD.VisitStatus <> NEW.VisitStatus
 AND NOT (
        (OLD.VisitStatus = 'Scheduled'
         AND NEW.VisitStatus IN ('InProgress', 'Cancelled'))
     OR (OLD.VisitStatus = 'InProgress'
         AND NEW.VisitStatus = 'Completed')
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid maintenance visit status change');
END;

-- Starting a visit requires at least one active technician and
-- exactly one Lead who is also an active technician.
CREATE TRIGGER maintenance_visit_start_requires_team
BEFORE UPDATE OF VisitStatus ON MAINTENANCE_VISIT
WHEN OLD.VisitStatus <> 'InProgress'
 AND NEW.VisitStatus = 'InProgress'
 AND (
     NOT EXISTS (
         SELECT 1
         FROM VISIT_ASSIGNMENT AS a
         JOIN EMPLOYEE AS e ON e.EmployeeID = a.EmployeeID
         WHERE a.VisitID = NEW.VisitID
           AND e.JobRole = 'Technician'
           AND e.IsActive = 1
     )
     OR (
         SELECT COUNT(*)
         FROM VISIT_ASSIGNMENT AS a
         JOIN EMPLOYEE AS e ON e.EmployeeID = a.EmployeeID
         WHERE a.VisitID = NEW.VisitID
           AND a.AssignmentRole = 'Lead'
           AND e.JobRole = 'Technician'
           AND e.IsActive = 1
     ) <> 1
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Starting a visit requires an active technician and exactly one active technician Lead'
    );
END;

-- Starting the first visit advances its request to InProgress.
CREATE TRIGGER maintenance_visit_start_advances_request
AFTER UPDATE OF VisitStatus ON MAINTENANCE_VISIT
WHEN OLD.VisitStatus = 'Scheduled'
 AND NEW.VisitStatus = 'InProgress'
BEGIN
    UPDATE SERVICE_REQUEST
    SET RequestStatus = 'InProgress'
    WHERE RequestID = NEW.RequestID
      AND RequestStatus = 'Open';
END;

-- A request can only be resolved after a completed visit, with no
-- remaining Scheduled or InProgress visits.
CREATE TRIGGER request_resolution_requires_completed_work
BEFORE UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> 'Resolved'
 AND NEW.RequestStatus = 'Resolved'
 AND (
     NOT EXISTS (
         SELECT 1
         FROM MAINTENANCE_VISIT
         WHERE RequestID = NEW.RequestID
           AND VisitStatus = 'Completed'
     )
     OR EXISTS (
         SELECT 1
         FROM MAINTENANCE_VISIT
         WHERE RequestID = NEW.RequestID
           AND VisitStatus IN ('Scheduled', 'InProgress')
     )
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Resolution requires completed work and no unfinished visits'
    );
END;

-- A request cannot be cancelled while any visit is InProgress.
CREATE TRIGGER request_cancellation_requires_no_active_visit
BEFORE UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> 'Cancelled'
 AND NEW.RequestStatus = 'Cancelled'
 AND EXISTS (
     SELECT 1
     FROM MAINTENANCE_VISIT
     WHERE RequestID = NEW.RequestID
       AND VisitStatus = 'InProgress'
 )
BEGIN
    SELECT RAISE(ABORT, 'Cannot cancel a request during an InProgress visit');
END;

-- Cancel any remaining Scheduled visits when their request is cancelled.
CREATE TRIGGER request_cancellation_cancels_scheduled_visits
AFTER UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> 'Cancelled'
 AND NEW.RequestStatus = 'Cancelled'
BEGIN
    UPDATE MAINTENANCE_VISIT
    SET VisitStatus = 'Cancelled'
    WHERE RequestID = NEW.RequestID
      AND VisitStatus = 'Scheduled';
END;

-- BR43: Reject invalid or future visit completion timestamps.
-- The table CHECK constraints already require CompletedAt on a
-- completed visit and prohibit it for other statuses.
CREATE TRIGGER maintenance_visit_completed_at_must_be_valid
BEFORE UPDATE OF VisitStatus, CompletedAt ON MAINTENANCE_VISIT
WHEN NEW.CompletedAt IS NOT NULL
 AND (
     datetime(NEW.CompletedAt) IS NULL
     OR datetime(NEW.CompletedAt) > datetime('now', 'localtime')
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Completion time must be valid and not in the future'
    );
END;
