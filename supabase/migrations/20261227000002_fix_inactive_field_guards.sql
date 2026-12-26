-- These two guards check current_user, but they were SECURITY DEFINER. Inside
-- such a function current_user is the function's owner, never the caller, so
-- the checks always passed: a person could move a chat to someone else, and an
-- organization owner could mark their own organization as verified.
-- Running them as the caller makes the existing checks work as written.
--
-- fn_protect_user_session_privileged_fields has the same mistake but is left
-- alone: the app signs out other devices by updating those columns directly,
-- so that needs a server function first.
ALTER FUNCTION public.fn_protect_conversation_immutable_fields() SECURITY INVOKER;
ALTER FUNCTION public.fn_protect_organization_privileged_fields() SECURITY INVOKER;
