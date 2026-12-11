$(function () {
  const context = $('#userApp').data('context-path') || '';
  const cards = $('#motoristaCards');
  const requestBody = $('#requestTableBody');
  const driversById = new Map();
  const feedback = $('#userFeedback');

  function message(text, kind) {
    feedback.removeClass('d-none alert-success alert-danger alert-warning')
      .addClass('alert alert-' + (kind || 'success')).text(text);
  }

  function loadFiles(driverId, target) {
    $.getJSON(context + '/api/arquivos', { motoristaId: driverId }).done(function (response) {
      target.empty();
      const files = response.data || [];
      if (!files.length) target.append($('<li class="small text-secondary">Sem anexos.</li>'));
      files.forEach(function (file) {
        target.append($('<li class="small"></li>').append(
          $('<a></a>').attr('href', file.downloadUrl).text(file.nome)
        ));
      });
    }).fail(function () { target.empty().append($('<li class="small text-secondary">Anexos indisponíveis.</li>')); });
  }

  function loadDrivers() {
    cards.empty().append($('<div class="col-12 text-secondary">Carregando...</div>'));
    $.getJSON(context + '/api/motoristas').done(function (response) {
      const drivers = response.data || [];
      driversById.clear();
      $('#requestDriver').find('option:not(:first)').remove();
      cards.empty();
      if (!drivers.length) cards.append($('<div class="col-12 text-secondary">Nenhum motorista disponível.</div>'));
      drivers.forEach(function (driver) {
        driversById.set(String(driver.id), driver);
        $('#requestDriver').append($('<option></option>').val(driver.id).text(driver.nome + ' — CPF ' + driver.cpf));
        const col = $('<div class="col-12 col-md-6 col-xl-4"></div>');
        const card = $('<article class="card border-0 shadow-sm h-100"></article>');
        const body = $('<div class="card-body"></div>');
        body.append($('<h3 class="h5"></h3>').text(driver.nome));
        body.append($('<p class="text-secondary small mb-3"></p>').text('CPF: ' + driver.cpf));
        body.append($('<h4 class="small fw-semibold">Imagens e anexos</h4>'));
        const list = $('<ul class="attachment-list list-unstyled mb-0"></ul>');
        list.append($('<li class="small text-secondary">Carregando...</li>'));
        body.append(list);
        card.append(body);
        col.append(card);
        cards.append(col);
        loadFiles(driver.id, list);
      });
    }).fail(function (xhr) {
      cards.empty().append($('<div class="col-12 text-danger"></div>').text(xhr.responseJSON?.message || 'Não foi possível consultar motoristas.'));
    });
  }

  function loadRequests() {
    requestBody.html('<tr><td colspan="4" class="text-secondary p-4">Carregando...</td></tr>');
    $.getJSON(context + '/api/solicitacoes-liberacao').done(function (response) {
      const requests = response.data || [];
      requestBody.empty();
      if (!requests.length) {
        requestBody.append($('<tr><td colspan="4" class="text-secondary p-4">Você ainda não criou solicitações.</td></tr>'));
        return;
      }
      requests.forEach(function (item) {
        const row = $('<tr></tr>');
        row.append($('<td></td>').text(item.id));
        row.append($('<td></td>').text(item.motoristaNome));
        row.append($('<td></td>').text(item.finalidade));
        row.append($('<td></td>').append($('<span class="badge text-bg-warning"></span>').text(item.status)));
        requestBody.append(row);
      });
    }).fail(function (xhr) {
      requestBody.empty().append($('<tr><td colspan="4" class="text-danger p-4"></td></tr>').text(xhr.responseJSON?.message || 'Falha ao carregar solicitações.'));
    });
  }

  $('#requestForm').on('submit', function (event) {
    event.preventDefault();
    const driverId = $('#requestDriver').val();
    if (!driversById.has(String(driverId))) { message('Selecione um motorista válido.', 'danger'); return; }
    const button = $('#sendRequest').prop('disabled', true).text('Enviando...');
    $.ajax({
      url: context + '/api/solicitacoes-liberacao', method: 'POST',
      contentType: 'application/json; charset=UTF-8', dataType: 'json',
      data: JSON.stringify({ motoristaId: Number(driverId), finalidade: $('#requestPurpose').val() })
    }).done(function (response) {
      message(response.message || 'Solicitação registrada.', 'success');
      $('#requestPurpose').val('');
      loadRequests();
    }).fail(function (xhr) { message(xhr.responseJSON?.message || 'Não foi possível registrar a solicitação.', 'danger'); })
      .always(function () { button.prop('disabled', false).text('Enviar solicitação'); });
  });

  $('#refreshMotoristas').on('click', loadDrivers);
  $('#refreshRequests').on('click', loadRequests);
  $('#logoutButton').on('click', function () {
    $.ajax({ url: context + '/api/auth/logout', method: 'POST', dataType: 'json' })
      .always(function () { window.location.assign(context + '/login'); });
  });
  $.getJSON(context + '/api/auth/me').done(function (response) { $('#userName').text(response.data?.nome || 'Usuário'); });
  loadDrivers();
  loadRequests();
});
