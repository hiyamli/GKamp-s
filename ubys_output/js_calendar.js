var _fullCalendarDATA = null;

//attacht resize event to window and set fullcalendar height property
$(document).ready(function () {
  $("#full-calendar-modal").on("shown.bs.modal", function () {
    initFullCalendar();
    //$("#full-calendar").fullCalendar('render');
  })
});

function getHtmlOfEvent(event, bindButton) {
  var _html = "";
  _html += "<div class='row form-group text-left'>";
  _html += "  <div class='col-md-12'>";
  _html += "    <table class='table table-condensed table-striped' style='font-size: 0.85em;'>";
  _html += "    <thead>";
  _html += "      <th>Başlangıç</th>";
  _html += "      <th>Bitiş</th>";
  _html += "      <th>Açıklama</th>";
  if (bindButton) {
    _html += "      <th>Link</th>";
  }

  _html += "    </thead>";
  _html += "    <tbody>";
  if (event.childs != null && event.childs.length > 0) {
    for (var i = 0; i < event.childs.length; i++) {
      _html += "    <tr>";
      _html += "      <td>" + moment(event.childs[i].start).format("DD.MM.YYYY HH:mm") + "</td>";
      _html += "      <td>" + (event.childs[i].end ? moment(event.childs[i].end).format("DD.MM.YYYY HH:mm") : "") + "</td>";
      _html += "      <td>" + event.childs[i].description + "</td>";
      if (bindButton) {
        _html += "      <td><a class='btn btn-info btn-xs' href='" + event.childs[i].url + "' target='_blank'><i class='fa fa-eye fa-fw'></i></a></td>";
      }
      _html += "    </tr>";
    }
  }

  _html += "    </tbody>";
  _html += "    </table>";
  _html += "  </div>";
  _html += "</div>";
  return _html;
}

function initFullCalendar() {
  if (_fullCalendarDATA) {
    $('#full-calendar').fullCalendar({
      //options
      height: 600,
      //header: {
      //  center: 'month' // agendaFourDay,listWeek buttons for switching between views
      //},
      defaultView: 'month',
      editable: true,
      events: _fullCalendarDATA,
      eventLimit: true, // for all non-agenda views
      disableDragging: true,
      views: {
        month: {
          eventLimit: 4 // adjust to 6 only for agendaWeek/agendaDay
        }
      },
      timeFormat: 'H(:mm)',
      locale: 'tr',
      eventRender: function (event, element) {
        element.popover({
          html: true,
          title: event.title,
          placement: 'top',
          container: 'body',
          content: getHtmlOfEvent(event, false),
          trigger: 'hover'
        }).popover('show');
      },
      eventClick: function (calEvent, jsEvent, view) {
        jsEvent.preventDefault();
        if (calEvent.url) {
          IkcJs.GotoUrl(calEvent.url, "_blank");
        } else {
          BootstrapDialog.show({
            closable: false,
            type: BootstrapDialog.TYPE_INFO,
            title: calEvent.title,
            message: getHtmlOfEvent(calEvent, true),
            buttons: [{
              icon: "",
              label: "TAMAM",
              cssClass: 'btn-info',
              action: function (dialogItself) {
                dialogItself.close();
                //callback();
              }
            }]
          });
        }
      }
    });
  } else {
    var firstDate = new Date();
    showIndicator();
    jQuery.ajax({
      url: "/Calendar/GetMyCalendar",
      data: JSON.stringify({ type: 2, y: moment(firstDate).year(), m: moment(firstDate).month(), d: moment(firstDate).date() }),
      type: "POST",
      contentType: 'application/json; charset=utf-8',

      success: function (data) {
        //set fullcalendar height property
        _fullCalendarDATA = data;
        initFullCalendar();
      },
      complete: hideIndicator
    });
  }
}