$(function () {
  const context = $('#adminApp').data('context-path') || '';
  const table = $('#driverTableBody');
  const feedback = $('#adminFeedback');
  const cache = new Map();

  function showMessage(message, kind) {
    feedback.removeClass('d-none alert-success alert-danger alert-warning')
      .addClass('alert alert-' + (kind || 'success')).text(message);
  }

  function cell(value) { return $('<td>').text(value == null ? '' : value); }

  function filePanel(driver) {
    const section = $('<div class="col-12 col-lg-6"></div>');
    const card = $('<div class="card border-0 shadow-sm h-100"></div>');
    const body = $('<div class="card-body"></div>');
    body.append($('<h3 class="h6"></h3>').text(driver.nome));
    const list = $('<ul class="attachment-list list-unstyled mb-3"></ul>');
    list.append($('<li class="small text-secondary">Carregando anexos...</li>'));
    const form = $('<form class="file-upload-form d-flex flex-wrap gap-2 align-items-center"></form>').attr('data-driver-id', driver.id);
    form.append($('<input class="form-control form-control-sm" type="file" name="arquivo" accept="image/jpeg,image/png,application/pdf" required>'));
    form.append($('<button class="btn btn-outline-primary btn-sm" type="submit">Enviar anexo</button>'));
    body.append(list, form);
    card.append(body);
    section.append(card);
    $.getJSON(context + '/api/arquivos', { motoristaId: driver.id }).done(function (response) {
      list.empty();
      const files = response.data || [];
      if (!files.length) list.append($('<li class="small text-secondary">Nenhum anexo cadastrado.</li>'));
      files.forEach(function (file) {
        const link = $('<a class="small"></a>').attr('href', file.downloadUrl).text(file.nome);
        list.append($('<li class="mb-1"></li>').append(link));
      });
    }).fail(function () { list.empty().append($('<li class="small text-danger">Não foi possível consultar os anexos.</li>')); });
    return section;
  }

  function renderDrivers(drivers) {
    cache.clear();
    table.empty();
    $('#attachmentLists').empty();
    if (!drivers.length) {
      table.append($('<tr><td colspan="3" class="text-secondary p-4">Nenhum motorista cadastrado.</td></tr>'));
      return;
    }
    drivers.forEach(function (driver) {
      cache.set(String(driver.id), driver);
      const row = $('<tr></tr>').attr('data-id', driver.id);
      row.append(cell(driver.nome), cell(driver.cpf));
      const actions = $('<td class="text-end driver-actions"></td>');
      actions.append($('<button type="button" class="btn btn-sm btn-outline-primary me-1" data-action="edit">Editar</button>'));
      actions.append($('<button type="button" class="btn btn-sm btn-outline-danger" data-action="delete">Excluir</button>'));
      row.append(actions);
      table.append(row);
      $('#attachmentLists').append(filePanel(driver));
    });
  }

  function loadDrivers() {
    table.html('<tr><td colspan="3" class="text-secondary p-4">Carregando...</td></tr>');
    $.getJSON(context + '/api/motoristas').done(function (response) {
      renderDrivers(response.data || []);
    }).fail(function (xhr) {
      table.html('<tr><td colspan="3" class="text-danger p-4">' + $('<div>').text(xhr.responseJSON?.message || 'Falha ao consultar motoristas.').html() + '</td></tr>');
    });
  }

  function resetForm() {
    $('#driverForm')[0].reset();
    $('#driverId').val('');
    $('#driverFormTitle').text('Cadastrar motorista');
    $('#saveDriver').text('Salvar');
    $('#cancelEdit').addClass('d-none');
  }

  $('#driverForm').on('submit', function (event) {
    event.preventDefault();
    const id = $('#driverId').val();
    const editing = Boolean(id);
    const payload = JSON.stringify({ nome: $('#driverName').val(), cpf: $('#driverCpf').val() });
    $('#saveDriver').prop('disabled', true);
    $.ajax({
      url: context + '/api/motoristas' + (editing ? '/' + encodeURIComponent(id) : ''),
      method: editing ? 'PUT' : 'POST',
      contentType: 'application/json; charset=UTF-8',
      dataType: 'json', data: payload
    }).done(function (response) {
      showMessage(response.message || 'Cadastro salvo.', 'success');
      resetForm();
      loadDrivers();
    }).fail(function (xhr) {
      showMessage(xhr.responseJSON?.message || 'Não foi possível salvar o motorista.', 'danger');
    }).always(function () { $('#saveDriver').prop('disabled', false); });
  });

  table.on('click', '[data-action="edit"]', function () {
    const driver = cache.get(String($(this).closest('tr').data('id')));
    if (!driver) return;
    $('#driverId').val(driver.id);
    $('#driverName').val(driver.nome);
    $('#driverCpf').val(driver.cpf);
    $('#driverFormTitle').text('Editar motorista');
    $('#saveDriver').text('Atualizar');
    $('#cancelEdit').removeClass('d-none');
    window.scrollTo({ top: 0, behavior: 'smooth' });
  });

  table.on('click', '[data-action="delete"]', function () {
    const id = $(this).closest('tr').data('id');
    if (!window.confirm('Excluir este motorista?')) return;
    $.ajax({ url: context + '/api/motoristas/' + encodeURIComponent(id), method: 'DELETE', dataType: 'json' })
      .done(function (response) { showMessage(response.message || 'Motorista excluído.', 'success'); loadDrivers(); })
      .fail(function (xhr) { showMessage(xhr.responseJSON?.message || 'Não foi possível excluir o motorista.', 'danger'); });
  });

  $('#attachmentLists').on('submit', '.file-upload-form', function (event) {
    event.preventDefault();
    const form = this;
    const data = new FormData(form);
    data.append('motoristaId', $(form).data('driver-id'));
    const button = $(form).find('button[type="submit"]');
    button.prop('disabled', true).text('Enviando...');
    $.ajax({ url: context + '/api/arquivos', method: 'POST', data: data, processData: false, contentType: false, dataType: 'json' })
      .done(function (response) { showMessage(response.message || 'Arquivo enviado.', 'success'); loadDrivers(); })
      .fail(function (xhr) { showMessage(xhr.responseJSON?.message || 'Não foi possível enviar o arquivo.', 'danger'); })
      .always(function () { button.prop('disabled', false).text('Enviar anexo'); });
  });

  $('#cancelEdit').on('click', resetForm);
  $('#refreshDrivers').on('click', loadDrivers);
  $('#logoutButton').on('click', function () {
    $.ajax({ url: context + '/api/auth/logout', method: 'POST', dataType: 'json' })
      .always(function () { window.location.assign(context + '/login'); });
  });
  $.getJSON(context + '/api/auth/me').done(function (response) { $('#adminUser').text(response.data?.nome || 'Administrador'); });
  loadDrivers();
});
