// Exemple de connexion navigateur à Supabase.
// Renommer/coller dans votre intégration seulement après avoir configuré le projet.
// La clé anon/public peut être côté navigateur si RLS est correctement configuré.
// Ne JAMAIS placer SUPABASE_SERVICE_ROLE_KEY ici.
const SUPABASE_URL = "https://chyepedwqawoxpasbbks.supabase.co";
const SUPABASE_ANON_KEY = "sb_publishable_sBAQSBh9xiJduVFlNk_W6g_KN-BxK7m";
// Ajoutez le SDK Supabase v2 dans la page avant ce fichier :
// <script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>
const safetySupabase = window.supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY);
