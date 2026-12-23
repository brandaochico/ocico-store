//= require_self
//= require checkout/address

Solidus.disableSaveOnClick = () => {
  const form = document.querySelector('form.edit_order');
  form.addEventListener('submit', () => {
    // form.elements, not querySelectorAll: the submit button sits outside the
    // form (in the order summary), tied to it by its form= attribute.
    const elements = [...form.elements].filter(element => ['submit', 'image'].includes(element.type));
    elements.forEach(element => {
      element.setAttribute('disabled', true);
      element.classList.remove('primary');
      element.classList.add('disabled');
    });
  });
};

// The confirm step's button only works once the terms are accepted.
window.addEventListener('DOMContentLoaded', () => {
  const termsCheckbox = document.getElementById('accept_terms_and_conditions');
  if (!termsCheckbox) return;

  const form = termsCheckbox.closest('form');
  const submitButton = form.querySelector('[type="submit"]');
  const requireTerms = () => { submitButton.disabled = !termsCheckbox.checked; };

  requireTerms();
  termsCheckbox.addEventListener('change', requireTerms);
  // Back button: the browser may bring the page back with the box as it was.
  window.addEventListener('pageshow', requireTerms);

  form.addEventListener('submit', () => {
    submitButton.textContent = termsCheckbox.dataset.submittingText;
    // Unticking and ticking again must not allow a second submit.
    termsCheckbox.removeEventListener('change', requireTerms);
  });
});
