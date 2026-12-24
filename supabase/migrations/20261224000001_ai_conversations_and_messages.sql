-- SKAVIA Centralized AI: Cross-Device Conversation & Replay Persistence
-- Preserves authenticated ownership via public.skavia_uid() and strict RLS isolation.

CREATE TABLE IF NOT EXISTS public.ai_conversations (
    conversation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    title VARCHAR(160) NOT NULL DEFAULT 'SKAVIA AI Chat',
    app_context VARCHAR(40) NOT NULL DEFAULT 'customer' CHECK (
        app_context IN ('customer', 'worker', 'business', 'team_leader')
    ),
    role_snapshot VARCHAR(40) NOT NULL DEFAULT 'customer',
    branch_code VARCHAR(20),
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.ai_messages (
    message_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id UUID NOT NULL REFERENCES public.ai_conversations(conversation_id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    role VARCHAR(20) NOT NULL CHECK (role IN ('user', 'assistant')),
    content TEXT NOT NULL,
    model_used VARCHAR(120),
    tool_timeline JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_error BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ai_conversations_user_updated
    ON public.ai_conversations(user_id, is_deleted, updated_at DESC);

CREATE INDEX IF NOT EXISTS idx_ai_messages_conv_created
    ON public.ai_messages(conversation_id, created_at ASC);

ALTER TABLE public.ai_conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS ai_conversations_owner_all ON public.ai_conversations;
CREATE POLICY ai_conversations_owner_all
    ON public.ai_conversations
    FOR ALL
    USING (user_id = public.skavia_uid())
    WITH CHECK (user_id = public.skavia_uid());

DROP POLICY IF EXISTS ai_messages_owner_all ON public.ai_messages;
CREATE POLICY ai_messages_owner_all
    ON public.ai_messages
    FOR ALL
    USING (
        user_id = public.skavia_uid()
        AND EXISTS (
            SELECT 1
            FROM public.ai_conversations c
            WHERE c.conversation_id = ai_messages.conversation_id
              AND c.user_id = public.skavia_uid()
        )
    )
    WITH CHECK (
        user_id = public.skavia_uid()
        AND EXISTS (
            SELECT 1
            FROM public.ai_conversations c
            WHERE c.conversation_id = ai_messages.conversation_id
              AND c.user_id = public.skavia_uid()
        )
    );

REVOKE ALL ON public.ai_conversations, public.ai_messages FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ai_conversations, public.ai_messages TO authenticated;
