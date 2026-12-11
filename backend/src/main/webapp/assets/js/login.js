$(function () {
  const app = $('#loginApp');
  const context = app.data('context-path') || '';
  const form = $('#loginForm');
  const feedback = $('#loginFeedback');
  const submit = $('#loginSubmit');

  form.on('submit', function (event) {
    event.preventDefault();
    feedback.addClass('d-none').removeClass('alert-danger alert-success').text('');
    submit.prop('disabled', true).text('Validando...');
    $.ajax({
      url: context + '/api/auth/login',
      method: 'POST',
      contentType: 'application/json; charset=UTF-8',
      dataType: 'json',
      data: JSON.stringify({ email: $('#email').val(), senha: $('#senha').val() })
    }).done(function (response) {
      if (response.status !== 'success' || !response.data || !response.data.redirect) {
        feedback.removeClass('d-none').addClass('alert alert-danger').text(response.message || 'Não foi possível iniciar a sessão.');
        submit.prop('disabled', false).text('Entrar');
        return;
      }
      window.location.assign(response.data.redirect);
    }).fail(function (xhr) {
      const message = xhr.responseJSON && xhr.responseJSON.message
        ? xhr.responseJSON.message
        : 'Falha de conexão. Tente novamente.';
      feedback.removeClass('d-none').addClass('alert alert-danger').text(message);
      submit.prop('disabled', false).text('Entrar');
    });
  });
});
