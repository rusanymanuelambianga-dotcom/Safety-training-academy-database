document.addEventListener('DOMContentLoaded', () => {

  // INSCRIPTION
  const registrationForm = document.querySelector('#registration-form');

  if (registrationForm) {
    registrationForm.addEventListener('submit', async (e) => {
      e.preventDefault();

      const data = Object.fromEntries(new FormData(registrationForm));
      const result = document.querySelector('#registration-result');

      try {
        const { data: account, error } =
          await safetySupabase.auth.signUp({
            email: data.email,
            password: data.password,
            options: {
              data: {
                full_name: data.name
              }
            }
          });

        if (error) throw error;

        result.classList.remove('hidden');
        result.textContent = account.session
          ? 'Compte créé avec succès. Vous pouvez vous connecter.'
          : 'Compte créé. Vérifiez votre courriel pour confirmer votre inscription.';

        registrationForm.reset();

      } catch (error) {
        result.classList.remove('hidden');
        result.textContent = 'Erreur : ' + error.message;
      }
    });
  }

  // CONNEXION
  const loginForm = document.querySelector('#login-form');

  if (loginForm) {
    loginForm.addEventListener('submit', async (e) => {
      e.preventDefault();

      const email = loginForm.elements.email.value;
      const password = loginForm.elements.password.value;

      try {
        const { error } = await safetySupabase.auth.signInWithPassword({
          email,
          password
        });

        if (error) throw error;

        window.location.href = 'espace-etudiant.html';

      } catch (error) {
        alert('Erreur de connexion : ' + error.message);
      }
    });
  }

});
