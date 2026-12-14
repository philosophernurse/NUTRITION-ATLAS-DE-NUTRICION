"""Separate public roles from staff roles; revision: 0005_public_roles

Before this revision every anonymous guest and every self-registered public account
was created with the staff role "researcher". This revision:
  * allows the roles "guest" (anonymous, device journal) and "member" (self-registered);
  * reclassifies existing accounts:
      - synthetic guest addresses (@guest.nourish.invalid) with role researcher -> guest
      - researcher accounts created by public self-registration (audit event
        public_enrollment_completed) that never came through a staff invitation -> member
Staff accounts created by `manage.py` or by admin invitation keep their roles.
"""
from alembic import op

revision = "0005_public_roles"
down_revision = "0004_staff_invitations"
branch_labels = None
depends_on = None

ROLES = "('admin','researcher','reviewer','patient','member','guest')"


def upgrade():
    op.execute("ALTER TABLE accounts DROP CONSTRAINT IF EXISTS account_role_allowed")
    op.execute(f"ALTER TABLE accounts ADD CONSTRAINT account_role_allowed CHECK (role IN {ROLES})")
    op.execute("""UPDATE accounts SET role = 'guest'
                  WHERE role = 'researcher' AND email LIKE '%@guest.nourish.invalid'""")
    op.execute("""UPDATE accounts SET role = 'member'
                  WHERE role = 'researcher'
                    AND id IN (SELECT actor_id FROM audit_events
                               WHERE operation = 'public_enrollment_completed' AND actor_id IS NOT NULL)
                    AND lower(email) NOT IN (SELECT lower(email) FROM account_invitations)""")


def downgrade():
    raise RuntimeError("Role reclassification rollback requires explicit approval.")
