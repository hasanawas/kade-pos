import { createClient, type SupabaseClient } from '@supabase/supabase-js';

const url = import.meta.env.VITE_SUPABASE_URL as string | undefined;
const key = import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined;

/** Null when the app is built without cloud settings: it then runs as a stand-alone demo till. */
export const supabase: SupabaseClient | null = url && key ? createClient(url, key) : null;
export const cloudConfigured = !!supabase;
