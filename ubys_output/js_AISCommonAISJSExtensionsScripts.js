/* Minification failed. Returning unminified contents.
(600,6): run-time error JS1004: Expected ';'
(602,8): run-time error JS1004: Expected ';'
(604,8): run-time error JS1004: Expected ';'
(606,8): run-time error JS1004: Expected ';'
(608,8): run-time error JS1004: Expected ';'
 */

// Opera 8.0+
var isOpera = (!!window.opr && !!opr.addons) || !!window.opera || navigator.userAgent.indexOf(' OPR/') >= 0;

// Firefox 1.0+
var isFirefox = typeof InstallTrigger !== 'undefined';

// Safari 3.0+ "[object HTMLElementConstructor]"
var isSafari = /constructor/i.test(window.HTMLElement) || (function (p) { return p.toString() === "[object SafariRemoteNotification]"; })(!window['safari'] || (typeof safari !== 'undefined' && safari.pushNotification));

// Internet Explorer 6-11
var isIE = /*@cc_on!@*/false || !!document.documentMode;

// Edge 20+
var isEdge = !isIE && !!window.StyleMedia;

// Chrome 1+
var isChrome = !!window.chrome && !!window.chrome.webstore;

// Blink engine detection
var isBlink = (isChrome || isOpera) && !!window.CSS;

(function (window) {
  $type = String;
  $type.__typeName = 'String';
  $type.__class = true;

  $prototype = $type.prototype;
  $prototype.endsWith = function String$endsWith(suffix) {
    /// <summary>Determines whether the end of this instance matches the specified string.</summary>
    /// <param name="suffix" type="String">A string to compare to.</param>
    /// <returns type="Boolean">true if suffix matches the end of this instance; otherwise, false.</returns>
    return (this.substr(this.length - suffix.length) === suffix);
  }

  $prototype.startsWith = function String$startsWith(prefix) {
    /// <summary >Determines whether the beginning of this instance matches the specified string.</summary>
    /// <param name="prefix" type="String">The String to compare.</param>
    /// <returns type="Boolean">true if prefix matches the beginning of this string; otherwise, false.</returns>
    return (this.substr(0, prefix.length) === prefix);
  }

  $prototype.trim = function String$trim() {
    /// <summary >Removes all leading and trailing white-space characters from the current String object.</summary>
    /// <returns type="String">The string that remains after all white-space characters are removed from the start and end of the current String object.</returns>
    return this.replace(/^\s+|\s+$/g, '');
  }

  $prototype.trimEnd = function String$trimEnd() {
    /// <summary >Removes all trailing white spaces from the current String object.</summary>
    /// <returns type="String">The string that remains after all white-space characters are removed from the end of the current String object.</returns>
    return this.replace(/\s+$/, '');
  }

  $prototype.trimStart = function String$trimStart() {
    /// <summary >Removes all leading white spaces from the current String object.</summary>
    /// <returns type="String">The string that remains after all white-space characters are removed from the start of the current String object.</returns>
    return this.replace(/^\s+/, '');
  }

  $type.format = function String$format(format, args) {
    /// <summary>Replaces the format items in a specified String with the text equivalents of the values of   corresponding object instances. The invariant culture will be used to format dates and numbers.</summary>
    /// <param name="format" type="String">A format string.</param>
    /// <param name="args" parameterArray="true" mayBeNull="true">The objects to format.</param>
    /// <returns type="String">A copy of format in which the format items have been replaced by the   string equivalent of the corresponding instances of object arguments.</returns>
    return String._toFormattedString(false, arguments);
  }

  $type._toFormattedString = function String$_toFormattedString(useLocale, args) {
    var result = '';
    var format = args[0];

    for (var i = 0; ;) {
      // Find the next opening or closing brace
      var open = format.indexOf('{', i);
      var close = format.indexOf('}', i);
      if ((open < 0) && (close < 0)) {
        // Not found: copy the end of the string and break
        result += format.slice(i);
        break;
      }
      if ((close > 0) && ((close < open) || (open < 0))) {
        if (format.charAt(close + 1) !== '}') {
          throw new Error('format stringFormatBraceMismatch');
        }

        result += format.slice(i, close + 1);
        i = close + 2;
        continue;
      }

      // Copy the string before the brace
      result += format.slice(i, open);
      i = open + 1;

      // Check for double braces (which display as one and are not arguments)
      if (format.charAt(i) === '{') {
        result += '{';
        i++;
        continue;
      }

      if (close < 0) throw new Error('format stringFormatBraceMismatch');

      // Find the closing brace

      // Get the string between the braces, and split it around the ':' (if any)
      var brace = format.substring(i, close);
      var colonIndex = brace.indexOf(':');
      var argNumber = parseInt((colonIndex < 0) ? brace : brace.substring(0, colonIndex), 10) + 1;

      if (isNaN(argNumber)) throw new Error('format stringFormatInvalid');

      var argFormat = (colonIndex < 0) ? '' : brace.substring(colonIndex + 1);

      var arg = args[argNumber];
      if (typeof (arg) === "undefined" || arg === null) {
        arg = '';
      }

      // If it has a toFormattedString method, call it.  Otherwise, call toString()
      if (arg.toFormattedString) {
        result += arg.toFormattedString(argFormat);
      }
      else if (useLocale && arg.localeFormat) {
        result += arg.localeFormat(argFormat);
      }
      else if (arg.format) {
        result += arg.format(argFormat);
      }
      else
        result += arg.toString();

      i = close + 1;
    }

    return result;
  }
})(window);

// "/Date(1224043200000)/" gibi json date i "Wed Oct 15 2008 07:00:00 GMT+0300 (GTB Daylight Time)" halindeki js date e cevirir.
String.prototype.toJsDate = function () {
  return moment(this)._d;
};

String.prototype.toJsonDate = function () {
  return JSON.parse(JSON.stringify(this));
};
Date.prototype.toJsonDate = function () {
  return JSON.parse(JSON.stringify(this));
};

//js date in kısa tarih biçimini verir. 01.01.2015 gibi
String.prototype.convert2ShortDateString = function () {
  var result = "";
  if (this != null && this != "") {
    result = moment(this.toString()).format("DD.MM.YYYY");
    //var cdaty = new Date(this);
    //result = cdaty.toLocaleDateString();
  }
  return result;
};
Date.prototype.convert2ShortDateString = function () {
  var result = "";
  if (this != null && this != "") {
    result = moment(this).format("DD.MM.YYYY");
  }
  return result;
};

//js date in kısa saat biçimini verir. 10:00 gibi
String.prototype.convert2TimeString = function () {
  var result = "";
  if (this != null && this != "") {
    //var cdaty = new Date(this);
    //var dp2 = cdaty.getUTCHours();
    //var dp3 = cdaty.getMinutes();
    //if (parseInt(dp2) < 10) { dp2 = "0" + dp2; }
    //if (parseInt(dp3) < 10) { dp3 = "0" + dp3; }
    //result = dp2 + ":" + dp3;
    result = moment(this.toString()).format("HH:mm");
  }
  return result;
};
Date.prototype.convert2TimeString = function () {
  var result = "";
  if (this != null && this != "") {
    result = moment(this).format("HH:mm");
  }
  return result;
};

//js date in uzun tarih biçimini verir. 01.01.2015 10:00 gibi
String.prototype.convert2LongDateString = function () {
  var result = "";
  if (this != null && this != "") {
    //var cdaty = new Date(this);
    //var dp1 = cdaty.toLocaleDateString();
    //var dp2 = cdaty.getHours();
    //var dp3 = cdaty.getMinutes();
    //if (parseInt(dp2) < 10) { dp2 = "0" + dp2; }
    //if (parseInt(dp3) < 10) { dp3 = "0" + dp3; }
    //result = dp1 + " " + dp2 + ":" + dp3;
    result = moment(this.toString()).format("DD.MM.YYYY HH:mm");
  }
  return result;
};
Date.prototype.convert2LongDateString = function () {
  var result = "";
  if (this != null && this != "") {
    result = moment(this).format("DD.MM.YYYY HH:mm");
  }
  return result;
};

//gün ekleyip cıkarmaya yarar. js             "new Date().addDays(5);" gibi kullanılır.
Date.prototype.addDays = function (days) {
  var dat = new Date(this.valueOf());
  dat.setDate(dat.getDate() + days);
  return dat;
}

//array i clonlamak için kullanılır.
Array.prototype.cloneArray = function () {
  return JSON.parse(JSON.stringify(this));
};

//tek nesneyi clonlamak için kullanılır.
function cloneObject(obj) {
  return jQuery.extend(true, {}, obj);
}

// kullanım şekli "{0} {1} {2}".format("MVC", "Razor","Is The Best")
String.prototype.format = function () {
  var formatted = this;
  for (var arg in arguments) {
    formatted = formatted.replace("{" + arg + "}", arguments[arg]);
  }
  return formatted;
};

////türkçe karakterlerde I ve İ harflerini küçük / büyük harfe çevirirken hata oluşuyor genelde. bu hatayı engellemek için eklendi.
//String.prototype.toLCase = function () {
//	var result = this;
//	result = result.replace("I", "ı");
//	result = result.replace("İ", "i");
//	result = result.toLowerCase();
//	return result
//};
//String.prototype.toUCase = function () {
//	var result = this;
//	result = result.replace("ı", "I");
//	result = result.replace("i", "İ");
//	result = result.toUpperCase();
//	return result
//};



//portalda tutulan culturu bulup id sini verir.
function currentCultureId() {
  var result = 1;

  // alttaki local storage den gelicek. portal dan oraya koyuluyor.
  switch (localStorage.Culture) {
    case "tr-TR": result = 1; break;
    case "en-US": result = 2; break;
    case "de-DE": result = 3; break;
    default: result = 1; break;
  }

  return result;
}

//gelen e-mail in geçerli olup olmadıgını kontrol eder. bool sonuc doner.
function validateEmail(email) {
  var re = /^([\w-]+(?:\.[\w-]+)*)@((?:[\w-]+\.)*\w[\w-]{0,66})\.([a-z]{2,6}(?:\.[a-z]{2})?)$/i;
  return re.test(email);
}

//gelen string uzunlugunu belirtilen uzunluga getirir. telefon numaraları için kullanılır. kısa string geldiğinde basını 0 ile doldurur.
String.prototype.fixLen = function (len) {
  var str = this;
  if (str != null && str.length > 0) {
    if (str.length > len) {
      str = str.slice(str.length - len, str.length);
    }
    else if (str.length < len) {
      for (var i = 0; i < len - str.length; i++)
        str = "0" + str;
    }
  }
  else {
    for (var i = 0; i < len; i++)
      str += "0";
  }
  return str;
};

function validateTelephone(tel) {
  tel = tel != null && tel.length > 0 ? tel.replace(/ /g, "").replace('(', '').replace(')', '') : "";
  var re = /\d\d\d\d\d\d\d\d\d\d\d/;
  return re.test(tel);
}

//iki js tarih aralıgını gün, saat, dakika veya saniye olarak döner.
function timeSpan(startDate, endDate, format) {
  var diff = parseInt(endDate - startDate);
  switch (format) {
    case "d": return Math.floor(diff / (1000 * 60 * 60 * 24)); break;//gün
    case "h": return Math.floor(diff / (1000 * 60 * 60)); break;//saat
    case "m": return Math.floor(diff / (1000 * 60)); break;//dakika
    case "s": return Math.floor(diff / (1000)); break;//saniye
    case "": return 0; break;
  }
}


function fixStudentStatus(status, detailStatus) {
  if (detailStatus == 27 || detailStatus == 535 || detailStatus == 10302001) {
    return "Pasif";
  } else {
    switch (status) {
      case 10301: return "Kayıtlanmadı";
      case 10302: return "Aktif";
      case 10303: return "Mezun";
      case 10304: return "İlişigi Kesilmiş";
      case 10305: return "Kayıt Dondurma";
      case 10306: return "Lisans Programından Önlisans Derecesi ile Mezun";
      case 10307: return "Hazırlıktan Muaf";
      case 10308: return "Başarılı";
      case 10309: return "Başarısız";
    }
  }
}

//********************************************************//
//RANDOM GUID AND ID GENERATORS
//********************************************************//
function guid() {
  function s4() {
    return Math.floor((1 + Math.random()) * 0x10000)
      .toString(16)
      .substring(1);
  }
  return s4() + s4() + '-' + s4() + '-' + s4() + '-' +
    s4() + '-' + s4() + s4() + s4();
}

//********************************************************//
//randomString(10);        // "4Z8iNQag9v"
//randomString(10, "A");   // "aUkZuHNcWw"
//randomString(10, "N");   // "9055739230"
//********************************************************//
function randomString(len, an) {
  an = an && an.toLowerCase();
  var str = "", i = 0, min = an == "a" ? 10 : 0, max = an == "n" ? 10 : 62;
  for (i; i++ < len;) {
    var rOk = false;
    while (!rOk) {
      var r = Math.random() * (max - min) + min << 0;
      var temp = String.fromCharCode(r += r > 9 ? r < 36 ? 55 : 61 : 48);
      if (an != "n" || !(i == 1 && temp == "0")) {//numericte ilk rakam sıfır gelirse yenisini bulana kadar dön.
        str += temp;
        rOk = true;
      }
    }
  }
  return str;
}

/*****************************/

//Tablo.toExcel("SayfaAdı","DosyaAdı.xls") //tabloyu excel olarak download eder.
$.fn.toExcel = function (name, filename) {
  var _table = $(this);

  var template = '<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel" xmlns="http://www.w3.org/TR/REC-html40">';
  template += '<head><meta name="content-disposition" content="attachment; filename="' + filename + '">';
  template += '<meta http-equiv="content-type" content="application/vnd.ms-excel; charset=UTF-8">';
  template += '<!--[if gte mso 9]><xml><x:ExcelWorkbook><x:ExcelWorksheets><x:ExcelWorksheet><x:Name>{worksheet}</x:Name><x:WorksheetOptions><x:DisplayGridlines/></x:WorksheetOptions></x:ExcelWorksheet></x:ExcelWorksheets></x:ExcelWorkbook></xml><![endif]-->';
  template += '<style>td.no-number {mso-number-format:"\@" } </style > ';
  template += '</head><body><table>{table}</table></body></html>';

  var format = function (s, c) { return s.replace(/{(\w+)}/g, function (m, p) { return c[p]; }) };
  var ctx = { worksheet: name || 'Worksheet', table: _table.html() };

  saveAs(new Blob([format(template, ctx)], { type: "application/octet-stream" }), filename)
  //download(format(template, ctx), filename);
}

function downloadFromUrl(path, filename, postdata, pathFileName) {
  if (pathFileName == "" || pathFileName == undefined) { showError("Dosya indirme sırasında hata oluştu!"); return; }
  let pathFileRoot = "";
  let pathCorrect = "";
  if (path == "CommonExportPDF") {
    pathCorrect = "/AIS/Common/ExportPDF/";
  } else if (path == "BackofficeContent") {
    pathCorrect = "/AIS/Backoffice/Content/";
  } else if (path == "ReportsReport") {
    pathCorrect = "/AIS/Reports/Report/";
  }

  pathFileName = pathFileName.replace('/', '+');
  pathFileName = pathFileName.replace(' ', '+');

  pathFileRoot = pathCorrect + pathFileName;

  if (pathFileRoot == "" || pathCorrect == "") { showError("Dosya indirme sırasında hata oluştu!"); return; }
  pathFileRoot = location.origin + pathFileRoot;

  var xhr = new XMLHttpRequest();
  xhr.open('POST', pathFileRoot, true);
  xhr.setRequestHeader("Content-Type", "application/json;charset=UTF-8");
  xhr.responseType = 'blob';

  xhr.onload = function (e) {
    if (this.status == 200) {
      if (navigator.appVersion.toString().indexOf('.NET') > 0) {
        //IE 10+
        var blob = this.response;
        window.navigator.msSaveBlob(blob, filename);
      }
      else {
        var blob = new Blob([xhr.response], { type: 'application/octet-stream' });
        //var blobUrl = window.URL.createObjectURL(blob);
        var fileName = filename ? filename : xhr.getResponseHeader("filename");
        var reader = new FileReader();
        reader.onload = function (e) {
          showAISIndicator("Dosya yükleniyor...");
          var a = document.createElement("a");
          document.body.appendChild(a);
          a.style = "display: none";
          a.href = reader.result;
          a.download = fileName;
          a.click();
          setTimeout(function () {
            document.body.removeChild(a);
            hideAISIndicator();
            //window.URL.revokeObjectURL(blobUrl);
          }, 300);
        }
        reader.readAsDataURL(blob);
      }
    }
    else {
      showError("Dosya indirme sırasında hata oluştu!");
    }
    hideAISIndicator();
  };
  xhr.onprogress = function (e) {
    if (typeof e !== "undefined" && e && e.lengthComputable) {
      showAISIndicator(Math.floor((e.loaded / e.total) * 100) + '% indirme devam ediyor... Lütfen bekleyiniz...');
    }
  };
  showAISIndicator("Dosya hazırlanıyor.");
  xhr.send(JSON.stringify(postdata));
}

//DOWNLOAD
function download(data, strFileName, strMimeType) {
  var self = window, // this script is only for browsers anyway...
    u = "application/octet-stream", // this default mime also triggers iframe downloads
    m = strMimeType || u,
    x = data,
    D = document,
    a = D.createElement("a"),
    z = function (a) { return String(a); },

    B = self.Blob || self.MozBlob || self.WebKitBlob || z,
    BB = self.MSBlobBuilder || self.WebKitBlobBuilder || self.BlobBuilder,
    fn = strFileName || "download",
    blob,
    b,
    ua,
    fr;

  //if(typeof B.bind === 'function' ){ B=B.bind(self); }

  if (String(this) === "true") { //reverse arguments, allowing download.bind(true, "text/xml", "export.xml") to act as a callback
    x = [x, m];
    m = x[0];
    x = x[1];
  }

  //go ahead and download dataURLs right away
  if (String(x).match(/^data\:[\w+\-]+\/[\w+\-]+[,;]/)) {
    return navigator.msSaveBlob ?  // IE10 can't do a[download], only Blobs:
      navigator.msSaveBlob(d2b(x), fn) :
      saver(x); // everyone else can save dataURLs un-processed
  }//end if dataURL passed?

  try {
    blob = x instanceof B ?
      x :
      new B([x], { type: m });
  } catch (y) {
    if (BB) {
      b = new BB();
      b.append([x]);
      blob = b.getBlob(m); // the blob
    }
  }

  function d2b(u) {
    var p = u.split(/[:;,]/),
      t = p[1],
      dec = p[2] == "base64" ? atob : decodeURIComponent,
      bin = dec(p.pop()),
      mx = bin.length,
      i = 0,
      uia = new Uint8Array(mx);

    for (i; i < mx; ++i) uia[i] = bin.charCodeAt(i);

    return new B([uia], { type: t });
  }

  function saver(url, winMode) {
    if ('download' in a) { //html5 A[download]
      a.href = url;
      a.setAttribute("download", fn);
      a.innerHTML = "downloading...";
      D.body.appendChild(a);
      setTimeout(function () {
        a.click();
        D.body.removeChild(a);
        if (winMode === true) { setTimeout(function () { self.URL.revokeObjectURL(a.href); }, 250); }
      }, 66);
      return true;
    }

    //do iframe dataURL download (old ch+FF):
    var f = D.createElement("iframe");
    D.body.appendChild(f);
    if (!winMode) { // force a mime that will download:
      url = "data:" + url.replace(/^data:([\w\/\-\+]+)/, u);
    }

    f.src = url;
    setTimeout(function () { D.body.removeChild(f); }, 333);
  }//end saver

  if (navigator.msSaveBlob) { // IE10+ : (has Blob, but not a[download] or URL)
    return navigator.msSaveBlob(blob, fn);
  }

  if (self.URL) { // simple fast and modern way using Blob and URL:
    saver(self.URL.createObjectURL(blob), true);
  } else {
    // handle non-Blob()+non-URL browsers:
    if (typeof blob === "string" || blob.constructor === z) {
      try {
        return saver("data:" + m + ";base64," + self.btoa(blob));
      } catch (y) {
        return saver("data:" + m + "," + encodeURIComponent(blob));
      }
    }

    // Blob but not URL:
    fr = new FileReader();
    fr.onload = function (e) {
      saver(this.result);
    };
    fr.readAsDataURL(blob);
  }
  return true;
} /* end download() */

//TEST EDİLECEK KULLANMAYIN SİLMEYİN GELİŞTİRİLİYOR:
//Serialize form to Object
$.fn.serializeObject = function () {
  var o = {};
  var a = this.serializeArray();
  $.each(a, function () {
    if (o[this.name] !== undefined) {
      if (!o[this.name].push) {
        o[this.name] = [o[this.name]];
      }
      if (this.value == 'on') {
        o[this.name].push((this.value == 'on' ? true : false) || '');
      } else {
        o[this.name].push(this.value || '');
      }
    } else {
      if (this.value == 'on') {
        o[this.name] = (this.value == 'on' ? true : false) || '';
      } else {
        o[this.name] = this.value || '';
      }
    }
  });
  return o;
};

function wait(ms) {
  return new Promise(resolve => setTimeout(resolve, ms));
}

async function gotoUrl(url, target) {
  var a = document.createElement("A");
  await wait(200);
  a.setAttribute("href", url);
  await wait(200);
  a.setAttribute("target", target != undefined ? target : "_blank");
  await wait(200);
  $("body").append(a);
  await wait(200);
  a.click();
  if (!isIE) {
    a.remove();
  }
}

function fixTooltip() {
  $(".tooltip").remove();
  initTooltipFix();
}

///order => [[ 0, 'desc' ], [ 1, 'asc' ]]
///pageLength => 10,20 veya 30 gibi
function loadDataTable(selector, disablePaging, pageLength, dontAddLengthMenuString, order, scrollX, scrollY) {
  if ($.fn.dataTable.isDataTable($(this))) {
    $(selector).DataTable().destroy();
  }

  var options = {};
  options.paging = disablePaging ? false : true;
  options.bPaginate = disablePaging ? false : true;

  options.lengthMenu = [[10, 25, 50, 100, -1], [10, 25, 50, 100, "Hepsi"]];
  options.pageLength = pageLength ? pageLength : -1;

  if (order) {
    options.order = order;
  }

  options.language = {
    "sProcessing": "İşleniyor...",
    "sLengthMenu": !dontAddLengthMenuString ? "Sayfa _MENU_ " : "_MENU_",
    "sZeroRecords": "Eşleşen Kayıt Bulunmadı",
    "sInfo": "  _TOTAL_ Kayıttan _START_ - _END_ Arası Kayıtlar",
    "sInfoEmpty": "Kayıt Yok",
    "sInfoFiltered": "( _MAX_ Kayıt İçerisinden Bulunan)",
    "sInfoPostFix": "",
    "sSearch": "Bul:",
    "sUrl": "",
    "oPaginate": {
      "sFirst": "|<",
      "sPrevious": "<<",
      "sNext": ">>",
      "sLast": ">|"
    }
  };

  if (scrollX) {
    options.scrollX = scrollX;
  }

  if (scrollY) {
    options.scrollY = scrollY;
    options.scrollCollapse = true;
    options.paging = false;
  }


  $(selector).each(function () {
    if (!$.fn.dataTable.isDataTable($(this))) {
      $(this).DataTable(options).columns().every(function () {
        var that = this;
        $('input', this.header()).on('keyup change', function () {
          if (this.type != 'checkbox' && that.search() !== this.value) {
            that.search($(this).val()).draw();
          }
        });
      });
    }
  });
}

/**
 * @param refresh
 * @param title
 * @param showContent
 * @param width
 * @param _class
 * @param liveSearch
 * @param actionsBox
 * @returns {}
 */
$.fn.toSelectpicker = function (refresh, title, container, width, _class, liveSearch, actionsBox) {
  if (refresh != undefined && refresh) {
    //value setlendiğinde basmaz refresh etmen lazım.
    $(this).selectpicker('refresh');
  }
  else {
    if (_class != undefined) {
      $(this).prop("class", "selectpicker" + _class);
    } else {
      $(this).prop("class", "selectpicker");
    }

    //$(this).attr("data-title", title != undefined ? title : "Seçiniz");
    //$(this).attr("data-live-search", liveSearch == undefined ? "true" : liveSearch);
    //$(this).attr("data-size", "10");
    //$(this).attr("data-actions-box", actionsBox == undefined ? "true" : actionsBox);
    //$(this).attr("data-width", width != undefined ? width : "100%");
    //$(this).attr("data-container", container != undefined ? container : "body");
    $(this).selectpicker({
      liveSearch: liveSearch == undefined ? true : liveSearch,
      title: title ? title : "Seçiniz",
      size: 10,
      actionsBox: actionsBox == undefined ? true : actionsBox,
      width: width ? width : "100%",
      container: container ? container : "body"
    });
  }
}

function showBasicPopup(html, title) {
  BootstrapDialog.show({
    closable: true,
    type: BootstrapDialog.TYPE_DEFAULT,
    title: title !== undefined && title !== '' ? title : '',
    message: html,
    buttons: []
  });
}

//image dosyasına canvas yapma
/// Örnek kullanım
//var _imageUrl = location.origin + $(".selected-student-img img").attr("src");
//convertToDataURLviaCanvas(_imageUrl, function (base64Img) {
//  $(".selected-student-img img").attr("src", base64Img);
//});

function convertToDataURLviaCanvas(url, callback, outputFormat) {
  var img = new Image();
  img.crossOrigin = 'Anonymous';
  img.onload = function () {
    var canvas = document.createElement('CANVAS');
    var ctx = canvas.getContext('2d');
    var dataURL;
    canvas.height = this.height;
    canvas.width = this.width;
    ctx.drawImage(this, 0, 0);
    dataURL = canvas.toDataURL(outputFormat);
    callback(dataURL);
    canvas = null;
  };
  img.src = url;
}

function convertFileToDataURLviaFileReader(url, callback) {
  var xhr = new XMLHttpRequest();
  xhr.responseType = 'blob';
  xhr.onload = function () {
    var reader = new FileReader();
    reader.onloadend = function () {
      callback(reader.result);
    }
    reader.readAsDataURL(xhr.response);
  };
  xhr.open('GET', url);
  xhr.send();
}

//random renk oluşturur
function randomColor() {
  return '#' + (0x1000000 + (Math.random()) * 0xffffff).toString(16).substr(1, 6);
  jQuery(".font-style").animate({ color: newColor }, 2000);
}

/***************************/
/* WORD EXPORT
/***************************/
//loadWordFile("examples/tagExample.docx", function (err, content) {
//  if (err) { throw e };
//  doc = new Docxtemplater(content);
//  doc.setData({
//    "first_name": "Hipp",
//    "last_name": "Edgar",
//    "phone": "0652455478",
//    "description": "New Website"
//  }
//  ) //set the templateVariables
//  doc.render() //apply them (replace all occurences of {first_name} by Hipp, ...)
//  out = doc.getZip().generate({ type: "blob" }) //Output the document using Data-URI
//  saveAs(out, "output.docx")
//})

//sadece bir içeriği dışarı aktarmak isterseniz
//$("#printDiv").wordExport(); da kullanılabilir

//var loadWordFile = function (templateUrl, callback) {
//  JSZipUtils.getBinaryContent(templateUrl, callback);
//}
function loadWordFile(url, callback) {
  JSZipUtils.getBinaryContent(url, function (err, data) {
    callback(null, data)
  });
}
/***************************/
/***************************/

function encodeURIComponent4Image(image) {
  if (image == undefined || image == "") {
    return "data:image/png;base64," + encodeURIComponent("iVBORw0KGgoAAAANSUhEUgAAAOgAAADoCAMAAADSd1hKAAAABGdBTUEAAK/INwWK6QAAABl0RVh0U29mdHdhcmUAQWRvYmUgSW1hZ2VSZWFkeXHJZTwAAALHUExURRZWjhdXjhhXjxlYjxpZkBtakBxakR1bkR5bkR5ckh9ckiBdkiFekyJekyNfkyNflCRglCVhlSZhlSdilShilihjliljlipklytllyxlly1mmC5nmS9omTBomTFpmjJpmjJqmjNqmzRrmzVsmzZsnDdtnDdtnThunTlvnTpvnjtwnjxxnz1xnz5yoD9zoEBzoEF0oUJ1oUN2okR2okV3okZ3o0Z4o0d4pEh5pEl6pEp6pUt7pUx8pk19pk59pk9+p1B+p1B/qFKAqFOBqVSBqVWCqVWCqlaDqleEqliEq1mFq1qFrFqGrFuGrFyHrV6IrV+JrmCJrmGLr2KLr2OMsGSMsGWNsGWOsWePsWiPsmmQsmqRs2uSs2yStG2TtG6TtG+VtXCVtXGWtnKWtnOXtnSXt3SYt3WZuHaZuHeauHiauXmbuXmcuXqcunudunydun2eu36eu36fvH+gvICgvIGhvYKhvYOivYOjvoSjvoWkv4akv4ilwIimwImnwIuowYyowY2pwo2qwo6qw4+rw5Crw5GsxJKsxJKtxJOuxZSuxZWvxZavxpexx5ixx5myx5qyyJuzyJyzyJy0yZ21yZ61yZ+2yqC2yqG3y6G4y6K4y6O5zKS5zKW6zKa7zae8zai8zqm9zqq9z6u+z6y/z6y/0K3A0K7A0K/B0bDC0bHC0bHD0rLD0rPE07TE07XF07bG1LfH1LjH1bnI1brJ1bvJ1rvK1rzK173L177L17/M2MDN2MHO2cLO2cPP2cTQ2sXQ2sXR28bR28fS28jS3MnT3MrU3MrU3cvV3czV3s3W3s7X3s/X38/Y39DY39HZ4NLZ4NPa4NTb4dXc4tbc4tfd4tje49ne49nf49rf5Nvg5Nzg5N3h5d7i5d7i5t/j5uDj5uHk5+Ll5+Pl5+Pm6OTm6OXn6Obn6efo6ejp6unq6urq6+vr68Hc1GAAAAeqSURBVHja7dz7W0x5HMDxTzORRBSJii5ikFJam7RmybqV+/2yu1q3ELIXuy6tyC7WCmvZhE21uy6tO7FMlFxK6R6GiknT5cycP2Kt59lnn93FoznfT32+c877h36e1zM9c+Z8vp8zIMokUKAKVIEqUAWqQBWoAlWgClSBKlAFqkAVqAJVoApUgSpQBapAFagCVaAKVIEqUAWqQBWoApURtK6xeEVM6YtKXlaavHKnvtHqoEL95WUbdqltvb29vTxf5t3F1nV+3J26BmuCVmfNHtUXXpXfiGWm7CLrgNal753hC6+t09geY/VJp/iH5h1wU8Gbs3FX91j7RYbRzC/UXJQSCm+Zs3Z5iYHbd3RCR2hGAet1TRxCzUVxI9TQrNr13XTBzN87usYNml/Qqrt1nEEz3wNLsg36+FgNL9Am4cWfBBuwMM9vG3mANqTP1U5MPpPQGyxOPS5ZIA+t3N8LJKcO/Y06VJ/UBRhkMz6fOPRMV2DT9ybK0IbDfRk5wT7hMWFobbiaFRR88whDDzoAuxZUkoWWRzN0gvM6qlDzeReWUAjKM9OEFr3L1AnqCfdpQjO6s4VC56M0oattGENhWDZFaEUIayeoFgoEoT86MYeCY3IDOej5EYDQ4EJy0P0YTlDNEIhBa1egQGHgJWLQ8kAcqE00Lah5rRoHClNrSUFrw5CcYJdECmoMx4Kqj5CCVvqhQX8mBU0FtGIFStDteNCQRkrQNXhQTQkl6FY8aO8CStBjeFC/SkrQB++gQQP1lKCm6WjQAWWUoMI0NKhvISVoYyQa1PMOqbuXbW1kAi3pgwXtmUsK+jgQC+qWTQpa2k8mUP1ALKj7TVrDsc9l8mEkHsGapXjl0YL+3g4J2reIFvSiAxLUr4IW9HpHJOggPS1oJtY7qimmBT1uhwT1LqAFTcf6shtupAW91B7pTGInsdO0cmccaJt0YlBBiwNtd4oYVJyJA22bQQ0ajQN1uUENuhkHutREDRqPA2X0ocsQmoxz+7KVHPTZSBToenJQMQrD6XiZGrToVAgG1L+BGPTRJEcVymU0dvFFEyWozgWwCntCCXrXE+/I+yklaEFvNOiUJkrQ+31kAi30RYOOqacEzfNCgy4i9albosFyOp4jdR0V0JYB3XJIQU2rsaDUJvUHVEhQ/4e0oKexzl76l9GCXsKa1FMbYP+K9a8bQWyAnY10fVEfpHbjvQEH2v48Neg2HKg9OWgi0qT+CjVoBc6m0bgGalBxFgo0gdwU0IRz+LKDHhTn8OVrenPd3F4ITm0lPWjVYAToPJEe9IE/AnQNQWjDFIRFwNsEoWIG+/M0rZEi9A/mI09WmxqMoTWpHoyho3JJQkXxZKhXB4bOyNsmolChpvDU+s6MmEGx9xi+NISfy5vDZMiZkfmI6atCgDJ5lrTHA8avCgF6mAk0nz70Kouf+1ki0oeKKxlAf+ABuooBNJUHKIvnoA/xAL0nfZ+hQy4PUH2QZOgEMw9Qw3DJ0MUiD9BnYfSuLijQh9InvDFcQOslP/DtcoULqHhc6lnpkBo+oNlSf054uIEP6HWp33aHVvEBrf9K4ploqsAHVPxF2oNq3sUiJ9ACaWvnWw28QMV8KQ9wRdwVuYE+vzrVYmdotsgPVBSbEiw8ihmZJXIFFcUci+7WJueJvEGNMyxwup4VuYNatJATXM0hdIcFUE0xX9DywnL9CYsenFjNE7Rgb4DngOA+Fq1BDr1cUarnBNq0UcrubhdfL20eH1Cdj9Qb70lGLqDLJE9Sgrm4H70YIBnaM0GgDy37gMGgfnAmeWh1HJPdlAgDdWjhADYH+5/WEodGMfoVnK5xz0lD7/VntZLiHv+UMPTxcnbLN64baslCG9I6s4NCp1XVVKHF77NdBww/XksTmmjPeEcuaFsjQaghbRjz9U6fPQIxaJUueogXwmZyx9nn6ghBTyeHuwJS3WcfKqMBfZa0upctIGYbsv5GY2tDy3OXhdkDel6RCQXG1oPWndgb6A4tk53vnHRdq0CFsu9md1BBC2Y34MuMxpaG1qRM94OWr+PYmFtVLQctOrlxjBO0Uj7alAstAhWS4oLbQ2vWxmVRcjUy9Glx/GRnaP1sQhece4QHzT46WgNU6hG8/VIVBvRJ4mc9HYBUThP3ljCG1lyP1aqAYP3mH6xlBhV0u8LcgWoOEVsyC1lADWlRrm2BcmpnbWK2RGhT2Z5IFXCQZmGKwXJocea8fg7ASd20u3OMFkFrzo52AZ6y7/XNzWZDjfnrxncD3lIN3ZRlbA608uSEAOAzj3FpBW8Lzd3t3wn4rdOgxNy3gOo3zdOogO9UYfvLTW+ENuUkRNiAFWQfGKUTXgsVrn7kpgZryePD4+Wvhl5b4gJWlf3cfcL/oYZ4H7C6nKJu/Rd6eaEKrDHfnbf+BdWNBCtNFXa+/h+obiJYb5rtFX9DdZFgzXn8JLyECtemgHWnyTX9Bc0ZAdberPoXUHOMyuqhPnkvoPvUYP1tBrEsRAZOiAGLNt/5KxAeDwR59MBDJtBCN5lA73SXCTTLRSbQTCeZQE86yAR6tI1MoFtsZAJdKhMnfCIX6DS5QGfKBTpVLtCxcoEOlws0WC7Q/nKBusoF6usqj/4E7AeOhK7YZosAAAAASUVORK5CYII=");
  } else {
    return "data:image/png;base64," + encodeURIComponent(image);
  }
}



function showPopup(message, title, type) {
  if (!type) { type = "primary"; }
  BootstrapDialog.show({
    closable: false,
    type: swichMessageType(type),
    title: title !== undefined && title !== '' ? title : _resx.Warning,
    message: message !== undefined && message !== '' ? message : 'Pencereyi Kapatınız',
    buttons: [{
      cssClass: 'btn-' + type,
      label: _resx.Close,
      action: function (dialogItself) {
        dialogItself.close();
      }
    }]
  });
}

function swichMessageType(type) {
  switch (type) {
    case "info": return BootstrapDialog.TYPE_INFO
      break;
    case "primary": return BootstrapDialog.TYPE_PRIMARY
      break;
    case "success": return BootstrapDialog.TYPE_SUCCESS
      break;
    case "warning": return BootstrapDialog.TYPE_WARNING
      break;
    case "danger": return BootstrapDialog.TYPE_DANGER
      break;
    default: return BootstrapDialog.TYPE_DEFAULT
      break;
  }
}

function GetYearSemesterList() {
  var result = [];
  //sonra get year a ceviririz simdilik iş görür
  var Id = 1;
  for (var i = 2018 - 50; i < 2018 + 50; i++) {
    result.push({ Id: Id, Year: i, SemesterId: 10400 });
    result.push({ Id: Id + 1, Year: i, SemesterId: 10401 });
    Id += 2;
  }

  return result;
}

function isFloat(n) {
  return n === +n && n !== (n | 0);
}

function isInteger(n) {
  return n === +n && n === (n | 0);
}

//js cache teki nesnenin boyutunu görmek için kullanılır.
function memorySizeOf(obj) {
  var bytes = 0;

  function sizeOf(obj) {
    if (obj !== null && obj !== undefined) {
      switch (typeof obj) {
        case 'number':
          bytes += 8;
          break;
        case 'string':
          bytes += obj.length * 2;
          break;
        case 'boolean':
          bytes += 4;
          break;
        case 'object':
          var objClass = Object.prototype.toString.call(obj).slice(8, -1);
          if (objClass === 'Object' || objClass === 'Array') {
            for (var key in obj) {
              if (!obj.hasOwnProperty(key)) continue;
              sizeOf(obj[key]);
            }
          } else bytes += obj.toString().length * 2;
          break;
      }
    }
    return bytes;
  };

  function formatByteSize(bytes) {
    if (bytes < 1024) return bytes + " bytes";
    else if (bytes < 1048576) return (bytes / 1024).toFixed(3) + " KB";
    else if (bytes < 1073741824) return (bytes / 1048576).toFixed(3) + " MB";
    else return (bytes / 1073741824).toFixed(3) + " GB";
  };

  return formatByteSize(sizeOf(obj));
};

///adından belli E*** G****** gibi dönemesini sağlıyor.
function metniSansurle(data, isIdentity) {
  var result = "";
  if (isIdentity) {
    result = data.substring(0, 2) + "*******" + data.substring(9, 12);
  }
  else {
    var parts = data.split(" ");
    if (parts && parts.length > 0)
      $.Enumerable.From(parts).ForEach(function (x) {
        if (x != "") {
          if (x.length == 1) {
            result += x + " ";
          }
          else {
            result += x.substring(0, 1);
            for (var i = 0; i < x.length - 1; i++) {
              result += "*";
            }
            result += " ";
          }
        }
      });


  }

  return result;
};

//************************************************************************
//*************************************   Enumlar ************************
//************************************************************************

function getUniversityName() {
    switch (_customerId) {
        case 3: return "İZMİR KATİP ÇELEBİ ÜNİVERSİTESİ";
        case 102: return "BARTIN ÜNİVERSİTESİ";
        case 103: return "ARDAHAN ÜNİVERSİTESİ";
        case 104: return "YALOVA ÜNİVERSİTESİ";
        case 105: return "ÇANAKKALE ONSEKİZ MART ÜNİVERSİTESİ";
        case 106: return "OSTİM TEKNİK ÜNİVERSİTESİ";
        case 107: return "GAZİANTEP İSLAM BİLİM VE TEKNOLOJİ ÜNİVERSİTESİ";
    }
}

//lookupları ve  LookupListItemId alarak seçili dildeki adı döner.
function getLookupName(lookUps, Id) {
    var result = "";
    if (lookUps != null && lookUps.length > 0 && $.Enumerable.From(lookUps).Any(function (x) { return x.Id == Id })) {
        var item = $.Enumerable.From(lookUps).Where(function (x) { return x.Id == Id }).FirstOrDefault();
        result = item.Name;
        if (currentCultureId() != 1 && item.Languages != null && $.Enumerable.From(item.Languages).Any(function (x) { return x.CultureId == currentCultureId() })) {
            result = $.Enumerable.From(item.Languages).Where(function (x) { return x.CultureId == currentCultureId() }).FirstOrDefault().Name;
        }
    }
    return result;
}

//lookupları ve  LookupListItemId alarak seçili dildeki kodu döner.
function getLookupCode(lookUps, Id) {
    var result = "";
    if (lookUps != null && lookUps.length > 0 && $.Enumerable.From(lookUps).Any(function (x) { return x.Id == Id })) {
        var item = $.Enumerable.From(lookUps).Where(function (x) { return x.Id == Id }).FirstOrDefault();
        result = item.Code;
        if (currentCultureId() != 1 && item.Languages != null && $.Enumerable.From(item.Languages).Any(function (x) { return x.CultureId == currentCultureId() })) {
            result = $.Enumerable.From(item.Languages).Where(function (x) { return x.CultureId == currentCultureId() }).FirstOrDefault().Code;
        }
    }
    return result;
}

function getDayName(day, long) {
    var result = day;
    switch (parseInt(day)) {
        case 1: result = long ? "Pazartesi" : "Pzt"; break;
        case 2: result = long ? "Salı" : "Sal"; break;
        case 3: result = long ? "Çarşamba" : "Çar"; break;
        case 4: result = long ? "Perşembe" : "Per"; break;
        case 5: result = long ? "Cuma" : "Cum"; break;
        case 6: result = long ? "Cumartesi" : "Cts"; break;
        case 7: result = long ? "Pazar" : "Paz"; break;
    }
    return result;
}

//lookupta olmayan enumlar için
function getEnumDisplayName(enumName, enumId) {
    enumId = parseInt(enumId);
    var result = "";

    switch (enumName) {
        case "RegistrationPhase":
            switch (enumId) {
                case -4: result = "Kayıtlanma Sayfasına Girilmiş Ancak Ders Seçilmemiş"; break;
                case -2: result = _resx.KayitlanmaDonemiDisinda; break;
                case -1: result = _resx.SistemeGirmemis; break;
                case 1: result = _resx.DersSecimi; break;
                case 2: result = _resx.DanismanOnayinda; break;
                case 3: result = _resx.DanismanInceleme; break;
                case 4: result = _resx.OgrenciOnayinda; break;
                case 5: result = _resx.DanismanOnayladi; break;
                case 6: result = _resx.KayitTamamlandi; break;
                case 7: result = _resx.YazOkuluOnKayit; break;
                case 8: result = _resx.YazOkulKesinKayit; break;
            }
            break;
        case "EAcademicSemester":
            switch (enumId) {
                case 10400: result = _resx.Autumn; break;
                case 10401: result = _resx.Spring; break;
                case 10402: result = _resx.Summer; break;
                case 10403: result = "Güz Tek Ders"; break;
                case 10404: result = "Bahar Tek Ders"; break;
                case 10405: result = "Güz Ek Sınav"; break;
                case 10406: result = "Bahar Ek Sınav"; break;
                case 10411: result = "Yaz Tek Ders"; break;
            }
            break;
        case "EStudentApplicationAdresssType":
            switch (enumId) {
                case 1: result = _resx.Home; break;
                case 2: result = _resx.Job; break;
            }
            break;
        case "EStudentApplicationContactType":
            switch (enumId) {
                case 1: result = _resx.Telephone; break;
                case 2: result = _resx.EMail; break;
                case 3: result = _resx.Cellular; break;
                case 4: result = _resx.Public_Application_FriendsPhone; break;
                case 5: result = _resx.Public_Application_VizeUlke; break;
                case 6: result = _resx.Public_Application_ForeignPhone; break;
            }
            break;
        case "EActivityPackageType":
            switch (enumId) {
                case 18401: result = "Scorm"; break;
                case 18402: result = "Video"; break;
            }
            break;
        case "EStudentCourseSuccessStatus":
            switch (enumId) {
                case 13301: result = "Başarılı"; break;
                case 13302: result = "Başarısız"; break;
                case 13303: result = "Koşullu Başarılı"; break;
                case 13304: result = "Muaf"; break;
                case 13305: result = "Devamsız"; break;
                case 13306: result = "Durumu Netleşmemiş"; break;
                case 13307: result = "Yetmiş Ortalama İle Başarılı"; break;
                case 13308: result = "Transfer"; break;
                case 13313: result = "Durumu Netleşmemiş"; break;

            }
            break;
        case "EStudentTransferType":
            switch (enumId) {
                case 14701: result = "DGS"; break;
                case 14702: result = "Yatay Geçis"; break;
                case 14703: result = "Erasmus"; break;
                case 14704: result = "Yaz Okulu"; break;
                case 14705: result = "2.Üniversite"; break;
                case 14706: result = "Farabi"; break;
                case 14707: result = "Diğer Üniversite"; break;
                case 14708: result = "Mevlana"; break;
                case 14709: result = "667 ve 669 Sayılı KHK"; break;
                case 14710: result = "İlahiyat Lisans Tamamlama"; break;
                case 14711: result = "Öğrenci Affı"; break;
                case 14712: result = "Özel Öğrenci"; break;
                case 14799: result = "Diğer"; break;
            }
            break;

        case "ECourseRegistrationPhase":
            switch (enumId) {
                case 0: result = "Seçilmedi"; break;
                case 1: result = "Öğrenci Ekledi"; break;
                case 2: result = "Danışman Onayında"; break;
                case 3: result = "Danışman EKledi"; break;
                case 4: result = "Kayıt Tamamlandı"; break;
                case 5: result = "Yaz Okulu Ön Kayıt"; break;
                case 6: result = "Kayıtlanılan Ama Açılmayan Ders"; break;
            }
            break;

        case "ECourseStatusDetail":
            switch (enumId) {
                case 12201: result = "Kapanmış Ders Öğrenciler Muaf"; break;
                case 12202: result = "Kapanmış Ders Eski Öğrenciler Dersten Sorumlu"; break;
                case 12203: result = "Yerine Ders Açıldı"; break;
                case 12204: result = "Yerine Ders Açıldı Eski Öğrenciler Eski Dersi Okuyacak"; break;
                case 12205: result = "Yerine Ders Açıldı Eski Dersi Alanlar Bu Dersi Almış Görünecekler"; break;
            }
            break;

        case "EYoksisServiceType":
            switch (enumId) {
                case 19301: result = "Veri Aktarımı"; break;
                case 19302: result = "Öğrenci Sil"; break;
                case 19303: result = "Yök No ile TC Kimlik Numarası Güncelle"; break;
                case 19304: result = "Yök No ile YU Numarası Güncelle"; break;
                case 19305: result = "Yök Yabancı Öğrenci Ekle"; break;
                case 19306: result = "YU/TC Kimlik Numarası Güncelle"; break;
                case 19307: result = "Teyitleşme"; break;
                case 19308: result = "Statüye Göre Öğrenci Sayısı"; break;
                case 19309: result = "Statüye Göre Öğrenciler"; break;
                case 19310: result = "Statüye ve Birime Göre Öğrenciler"; break;
                case 19311: result = "Transkript Gönderimi"; break;
                case 19312: result = "Öğrenci İletişim Bilgisi Gönderimi"; break;
                case 19313: result = "Formasyon Veri Aktarımı"; break;
                case 19314: result = "Kabul Mektubu Ekle"; break;
                case 19315: result = "Kabul Mektubu Sil"; break;
                case 19316: result = "Hazırlık Veri Aktarımı"; break;
            }
            break;

        case "EYoksisResultType":
            switch (enumId) {
                case 20603: result = "Sistem Bildirimi"; break;
                default: result = "Başarısız"; break;
            }
            break;

        case "EStudentStatus":
            switch (enumId) {
                case 10301: result = "Kayıtlanmadı"; break;
                case 10302: result = "Aktif"; break;
                case 10303: result = "Mezun"; break;
                case 10304: result = "İlişigi Kesilmiş"; break;
                case 10305: result = "Kayıt Dondurma"; break;
                case 10306: result = "Lisans Programından Önlisans Derecesi ile Mezun"; break;
                case 10307: result = "Hazırlıktan Muaf"; break;
                case 10308: result = "Başarılı"; break;
                case 10309: result = "Başarısız"; break;
            }
            break;

        case "EStudentStatusDetail":
            switch (enumId) {
                case 3: result = "Kayıt Dondurmuş"; break;
                case 5: result = "(Ayrıldı) Mezun"; break;
                case 6: result = "(Ayrıldı) Kendi İsteği İle"; break;
                case 7: result = "(Ayrıldı) Yatay Geçiş İle-Üniversite Dışı"; break;
                case 8: result = "(Ayrıldı) Yatay Geçiş-Üniversite İçi"; break;
                case 9: result = "(Ayrıldı) Yönetim Kurulu Kararı İle"; break;
                case 10: result = "(Ayrıldı) Hazırlıktan Başarısızlık Nedeni İle"; break;
                case 11: result = "(Ayrıldı) Disiplinsizlik Nedeni İle"; break;
                case 12: result = "(Ayrıldı) Harç Yatırmadığı İçin"; break;
                case 13: result = "(Ayrıldı) Vefat"; break;
                case 14: result = "(Ayrıldı) Lisans Okurken Önlisans Derecli Mezun"; break;
                case 15: result = "(Ayrıldı) Diğer"; break;
                case 16: result = "Aktif"; break;
                case 17: result = "Kayıtlanmadı"; break;
                case 18: result = "Ders Kaydı Yaptı"; break;
                case 19: result = "Hazırlık Öğrencisi"; break;
                case 20: result = "Erasmus (Giden)"; break;
                case 21: result = "Farabi (Giden)"; break;
                case 22: result = "Mevlana (Giden)"; break;
                case 23: result = "E-Devlet Kayıt"; break;
                case 24: result = "Muaf"; break;
                case 25: result = "Anadal Programına Başladı"; break;
                case 26: result = "Özel Öğrenci (Giden)"; break;
                case 27: result = "Ders Kaydı Yapmadı"; break;
                case 28: result = "%10 a Giren Öğrenci"; break;
                case 29: result = "Zorunlu Yabancı Dil Hazırlık Sınıflarında Başarısız Olan Öğrencilerin Türkçe Öğretim Yapan Yükseköğretim Programlarına Yerleştirilmeleri nedeniyle ayrılanlar"; break;
                case 30: result = "Geçici kayıt (Lise Diploması Olmayanlar) ile kayıtlananların belirtilen tarihe kadar diplomalarını getirememesi"; break;
                case 31: result = "Yatay Geçiş - Üniversite İçi-Ek Madde 1"; break;
                case 32: result = "Yatay Geçiş - Üniversite Dışı-Ek Madde 1"; break;
                case 33: result = "YÖK Kararı ile aktarma"; break;
                case 34: result = "Yatay geçişten kendi isteği ile vazgeçme"; break;
                case 35: result = "Bilimsel Hazırlık Sınıfında Başarısızlık"; break;
                case 37: result = "TEBİB Özel Öğrenci"; break;
                case 38: result = "Gençlik, Spor Hizmet ve Faaliyetlerinde İşbirliği Protokolü"; break;
                case 39: result = "Azami Süre Sonunda Mezun Olamadı"; break;

                case 517: result = "Ek Sınav / Not Yükseltme Sınavı Hakkını Kullandı"; break;
                case 518: result = "(Ayrıldı) Lisans Derecesi İle Mezun Oldu"; break;
                case 519: result = "(Ayrıldı) İkinci Öğretimden Birinci Öğretime Geçti"; break;
                case 520: result = "Aktarım"; break;
                case 521: result = "(Kayıtlanmadı) Başvuru Kazanan (Asil)"; break;
                case 522: result = "(Kayıtlanmadı) Başvuru Kazanan (Yedek)"; break;
                case 525: result = "Tezli YüksekLisans Programından Tezsiz YüksekLisans Diploması Alarak Mezuniyet	"; break;
                case 526: result = "(Ayrıldı) Sahte Belge Sebebi İle Kayıt İptali	"; break;
                case 527: result = "Üniversite/Fakülte/MYO/YO/Bölüm isim değişikliğinden dolayı aktarım	"; break;
                case 528: result = "667 KHK kapsamında ÖSYM ve YÖK tarafından yerleştirilen öğrencilerin koordinatör üniversitelerden ilişik kesmeleri"; break;
                case 532: result = "Bakanlar Kurulu kararı ile aktarma	"; break;
                case 10302001: result = "İzinli(Türkçe Yeterlilik Seviyesi Nedeniyle)"; break;
            }
            break;

        case "ECourseType":
            switch (enumId) {
                case 12301: result = "Ders"; break;
                case 12302: result = "Yök Dersi"; break;
                case 12303: result = "Staj Dersi"; break;
                case 12304: result = "Tez Dersi"; break;
                case 12305: result = "Seminer Dersi"; break;
                case 12306: result = "Yabancı Dil Dersi"; break;
                case 12307: result = "Hazırlık Dersi"; break;
                case 12308: result = "Entegre Ders"; break;
                case 12309: result = "Uzmanlık Alan Dersi"; break;
                case 12310: result = "Kurum Dışı Ders"; break;
                case 12311: result = "Danışmanlık Dersi"; break;
            }
            break;

        case "EWorkcenterType":
            switch (enumId) {
                case 14401: result = "Sınıf"; break;
                case 14402: result = "Anfi"; break;
                case 14403: result = "Laboratuar"; break;
                case 14404: result = "Salon"; break;
                case 14405: result = "Seminer Odası"; break;
                case 14406: result = "Klinik"; break;
                case 14407: result = "Ö.Ü. Odası"; break;
                case 14408: result = "Atölye"; break;
            }
            break;

        case "EPrepExemptResult":
            switch (enumId) {
                case 16401: result = "Hazırlıktan Muaf"; break;
                case 16402: result = "Ortak Zorunlu Derslerden Muaf"; break;
                case 16403: result = "Hazırlık Ve Ortak Zorunlu Derslerden Muaf"; break;
            }
            break;
        case "EPrepExemptType":
            switch (enumId) {
                case 16201: result = "Muafiyet Sınavi İle Muaf"; break;
                case 16202: result = "Belge İle Muaf"; break;
                case 16203: result = "Anadili İngilizce"; break;
                case 16204: result = "İngilizce Program Hazırlıgını Okudu"; break;
                case 16205: result = "Turkçe Program Hazırlıgını Okudu"; break;
                case 16206: result = "Anadili Almanca"; break;
                case 16207: result = "Almanca Program Hazırlıgını Okudu"; break;
            }
            break;

        case "EDay":
            switch (enumId) {
                case 1: result = "Pazartesi"; break;
                case 2: result = "Salı"; break;
                case 3: result = "Çarşamba"; break;
                case 4: result = "Perşembe"; break;
                case 5: result = "Cuma"; break;
                case 6: result = "Cumartesi"; break;
                case 7: result = "Pazar"; break;
            }
            break;

        case "ECourseStudyType":
            switch (enumId) {
                case 16501: result = "Teorik"; break;
                case 16502: result = "Uygulama"; break;
                case 16503: result = "Laboratuvar"; break;
            }
            break;
        case "EStudentPermissionType":
            switch (enumId) {
                case 17401: result = "Mazeretli(Kayıt Dondurma)"; break;
                case 17402: result = "Raporlu"; break;
                case 17403: result = "Görevli"; break;
                case 17407: result = "Salgın Nedeniyle"; break;
                case 17408: result = "İzinli(Türkçe Yeterlilik Seviyesi Nedeniyle)"; break;
                case 17409: result = "Kurumda Çalışmak"; break;
                case 17410: result = "Askerlik Nedeni"; break;
                case 17411: result = "Ekonomik Nedenler"; break;
                case 17412: result = "Sağlık Nedeni"; break;
                case 17413: result = "Ailevi Nedenler"; break;
                case 17414: result = "Deprem"; break;
                case 17415: result = "Covid-19 Salgını"; break;
                case 17416: result = "Diğer Nedenler"; break;
            }
            break;

        case "EStatus":
            switch (enumId) {
                case 10201: result = "Aktif"; break;
                case 10202: result = "Kapalı"; break;
            }
            break;

        case "EModeOfInstruction":
            switch (enumId) {
                case 10701: result = "Birinci Öğretim"; break;
                case 10702: result = "İkinci Öğretim"; break;
                case 10703: result = "Uzaktan Eğitim"; break;
            }
            break;

        case "EActivityType":
            switch (enumId) {
                case 1: result = "Vize"; break;
                case 2: result = "Ödev"; break;
                case 3: result = "Quiz"; break;
                case 4: result = "Proje"; break;
                case 5: result = "Final"; break;
                case 7: result = "Deney"; break;
                case 21: result = "Gelişim Sınavı"; break;
                case 22: result = "Bütünleme"; break;
                case 24: result = "Vize (Büt)"; break;
                case 45: result = "Alt Final"; break;
                case 50: result = "Entegre"; break;
            }
            break;
        case "EInstitutionType":
            switch (enumId) {
                case 20101: result = "ASAL"; break;
                case 20102: result = "ÖSYM"; break;
                case 20103: result = "KYK"; break;
                case 20104: result = "YÖK"; break;
                case 20105: result = "MEB"; break;
            }
            break;

        case "PunishmentType":
            switch (enumId) {
                case 12401: result = "Uyarma"; break;
                case 12402: result = "Kınama"; break;
                case 12403: result = "Uzaklaştırma"; break;
                case 12404: result = "Çıkarma"; break;
            }
            break;
        case "TimeDescription":
            switch (enumId) {
                case 12501: result = "Gün"; break;
                case 12502: result = "Hafta"; break;
                case 12503: result = "Ay"; break;
                case 12504: result = "Dönem"; break;
                case 12505: result = "Yıl"; break;
            }
            break;
        case "EDebtType":
            switch (enumId) {
                case 13201: result = "Harç"; break;
                case 13202: result = "Kimlik Ücreti"; break;
                case 13203: result = "Harç Faizi"; break;
                case 13204: result = "Sınav Ücreti"; break;
                case 13205: result = "Enstitü Harç"; break;
                case 13206: result = "İkinci Öğretim Harç"; break;
                case 13207: result = "Uzaktan Eğitim Harç"; break;
                case 13208: result = "Sigorta Bedeli"; break;
                case 13209: result = "Yabancı Uyruklu Başvuru Ücreti"; break;
                case 13210: result = "Materyal Ücreti"; break;
                case 13211: result = "Kredi Harç Farkı"; break;
            }
            break;
        case "EDebtTypes":
            switch (enumId) {
                case 32002001: result = "Harç"; break;
                case 32002002: result = "Yurt"; break;
                case 32002003: result = "Depozito"; break;
                case 32002004: result = "Eğitim Bakiye"; break;
                case 32002005: result = "AKTS-1"; break;
                case 32002006: result = "AKTS-2"; break;
                case 32002007: result = "Yaz Okulu"; break;
                case 32002008: result = "667 KHK"; break;
                case 32002009: result = "Ders Ücreti-1"; break;
                case 32002010: result = "Bilimsel Hazırlık"; break;
                case 32002011: result = "Tez Ücreti"; break;
                case 32002012: result = "Hazırlık Kur"; break;
                case 32002013: result = "Ders Ücreti-2"; break;
                case 32002014: result = "Çap"; break;
                case 32002015: result = "Yandal"; break;
                case 32002016: result = "Tez Fark Ücreti"; break;
                case 32002017: result = "Yurt Yaz Okulu"; break;
                case 32002018: result = "Sertifika Programı"; break;
                case 32002019: result = "Ücret Farkı"; break;
                case 32002020: result = "Yurt Yemek Kahvaltı"; break;
                case 32002021: result = "Diğer"; break;
                case 32002022: result = "Eğitim İade"; break;
                case 32002023: result = "Cübbe Kiralama"; break;
                case 32002024: result = "Besyo Sınav"; break;
                case 32002025: result = "Yurt Günlük"; break;
                case 32002026: result = "İzutem-Kur"; break;
                case 32002027: result = "İzutem-Sınav"; break;
                case 32002028: result = "İzutem-Sınav Tekrarı"; break;
            }
            break;
        case "PermissionAuthorityType":
            switch (enumId) {
                case 17501: result = "Rektörlük Oluru"; break;
                case 17502: result = "YKK"; break;
            }
            break;

        case "ESuccessStatus":
            switch (enumId) {
                case 1: result = "Asil Kazandı"; break;
                case 2: result = "Yedek Kazandı"; break;
                default: result = "Kazanamadı"; break;
            }
            break;

        case "EStudentRegistrationPhase":
            switch (enumId) {
                case -2: result = "Kayıtlanma Dönemi Dışında"; break;
                case -1: result = "Sisteme Girmemiş"; break;
                case 1: result = "Ders Seçimi"; break;
                case 2: result = "Danışman Onayında"; break;
                case 3: result = "Danışman İnceleme"; break;
                case 4: result = "Öğrenci Onayında"; break;
                case 5: result = "Danışman Onayladı"; break;
                case 6: result = "Kayıt Tamamlandı"; break;
                case 7: result = "Yaz Okulu Ön Kayıt"; break;
                case 8: result = "Yaz Okulu Kesin Kayıt"; break;
            }
            break;
        case "EStudentAttendanceStatus":
            switch (enumId) {
                case 14201: result = "Devamlı"; break;
                case 14202: result = "Devamsız"; break;
            }
            break;

        case "EPrepStudentSuccessStatus":
            switch (enumId) {
                case 19001: result = "Başarılı"; break;
                case 19002: result = "Başarısız"; break;
                case 19003: result = "Muaf"; break;
            }
            break;

        case "EPrepForeignLanguageExamType":
            switch (enumId) {
                case 11901: result = "Dinleme-Anlama"; break;
                case 11902: result = "Yazma"; break;
                case 11903: result = "Okuma-Anlama"; break;
                case 11904: result = "Dil Yapısı"; break;
                case 11905: result = "Konuşma"; break;
            }
            break;
        case "EFormObjectType":
            switch (enumId) {
                case 15709:
                    result = "Sorular";
                    break;
                case 15706:
                    result = "Kitapçık Kodu";
                    break;
                case 15703:
                    result = "Sınıf Kodu";
                    break;
                case 15707:
                    result = "Sınav Kodu";
                    break;
                case 15708:
                    result = "Sınav Tarihi";
                    break;
                case 15702:
                    result = "Kimlik No";
                    break;
                case 15704:
                    result = "Ad";
                    break;
                case 15701:
                    result = "Öğrenci No";
                    break;
                case 15705:
                    result = "Soyad";
                    break;
                default:
                    break;
            }
            break;

        case "EEducationQualificationDegree":
            switch (enumId) {
                case 10601: return "Ön Lisans";
                case 10602: return "Lisans";
                case 10603: return "Tezli Yüksek Lisans";
                case 10604: return "Doktora";
                case 10605: return "Tezsiz Yüksek Lisans";
                case 10606: return "Hazırlık";
                case 1000000179: return "Uzmanlık";
            }
            break;

        case "EApplicationType":
            switch (enumId) {
                case 1: return "Enstitü";
                case 2: return "Uluslararası Öğrenci";
                case 3: return "Lisansüstü Yatay Geçiş";
                case 31: return "Tezsiz Lisansüstünden Tezliye Yatay Geçiş";
                case 4: return "Lisans Yatay Geçiş";
                case 41: return "Kurumlararası Yatay Geçiş";
                case 42: return "Kurumiçi Yatay Geçiş";
                case 43: return "Merkezi Yerleştirme Yatay Geçiş";
                case 44: return "Yurtdışı Üniversiteden Yatay Geçiş";
                case 5: return "ÇAP Başvurusu";
                case 7: return "Farabi Başvurusu";
                case 8: return "Mevlana Başvurusu";
                case 9: return "Erasmus Başvurusu";
                case 10: return "Formasyon Başvurusu";
                case 11: return "Özel Yetenek Sınavı";
                case 12: return "Güzel Sanatlar Yetenek Sınavı Başvurusu";
                case 13: return "Yaz Okulu Misafir Öğrenci Başvurusu";
                case 14: return "Yabancı Dil Sınavı Başvurusu";
                case 19: return "Eğitim Fakültesi Özel Yetenek Sınavı Başvurusu";
                case 20: return "Devlet Konservatuvarı Yetenek Sınavı";
            }
            break;

        case "EStudentDocumentRequestStatus":
            switch (enumId) {
                case 19901: return "Beklemede";
                case 19902: return "Onaylandı";
                case 19903: return "Reddedildi";
                case 19904: return "İptal Edildi";
            }
            break;

        case "EAdvisoryEventType":
            switch (enumId) {
                case 21301: return "Danışmanlık Toplantısı";
            }
            break;
        case "EFiscalRequestStatus":
            switch (enumId) {
                case 32000401: return "Değerlendiriliyor";
                case 32000402: return "Reddedildi";
                case 32000403: return "Onaylandı";
                case 32000404: return "Yeni";
            }
            break;
        case "ERebateRequestStatus":
            switch (enumId) {
                case 32000501: return "Değerlendiriliyor";
                case 32000502: return "Reddedildi";
                case 32000503: return "Onaylandı";
                case 32000504: return "Yeni";
            }
            break;
        case "EPaymentBankType":
            switch (enumId) {
                case 32000701: return "Ots";
                case 32000702: return "Havale";
                case 32000703: return "Pos";
            }
            break;
        case "EPaymentType":
            switch (enumId) {
                case 32000601: return "Peşin";
                case 32000602: return "Taksit";
            }
            break;
        case "ERebateType":
            switch (enumId) {
                case 32002101: return "İlişik Kesme";
                case 32002102: return "Sehven Ödeme";
                case 32002103: return "Fazla Ödeme";
            }
            break;

        case "ECurrencyType":
            switch (enumId) {
                case 32001501: return "TRY";
                case 32001502: return "EUR";
                case 32001503: return "USD";
            }
            break;

        case "ERequestStatus":
            switch (enumId) {
                case 1: return "Öğrenci Kontrolü";
                case 2: return "Komisyon Kontrolü";
                case 3: return "Öğrenci İşleri Kontrolü";
                case 4: return "Talep Tamamlandı";
                case 5: return "Talep Rededildi";
            }
            break;
    }
    return result;
}

function getEnumDescription(enumName, enumId) {
    enumId = parseInt(enumId);
    var result = "";

    switch (enumName) {
        case "RegistrationPhase":
            switch (enumId) {
                case -4: result = "Kayıtlanma Sayfasına Girilmiş Ancak Ders Seçilmemiş"; break;
                case -2: result = _resx.KayitlanmaDonemiDisinda; break;
                case -1: result = "Öğrenci Henüz Üniversite Bilgi Yönetim Sistemine Girmemiştir."; break;
                case 1: result = "Öğrenci Ders Seçimi Aşamasındadır."; break;
                case 2: result = "Danışman Henüz Onay Vermedi."; break;
                case 3: result = "Danışman Öğrencinin Dersleri Üzerinde Değişiklik Yapıyor."; break;
                case 4: result = "Danışman Yaptığı Değşiklikleri Öğrencinin Onayına Gönderdi. Öğrenciden Onay Bekleniyor. "; break;
                case 5: result = "Danışman Öğrencinin Ders Seçimlerini Onayladı."; break;
                case 6: result = _resx.KayitTamamlandi; break;
                case 7: result = _resx.YazOkuluOnKayit; break;
                case 8: result = _resx.YazOkulKesinKayit; break;
            }
            break;
    }
    return result;
}

function getExamName(typeId) {
    var result = "";
    switch (typeId) {
        case 1: result = "Giriş Sınavı"; break;
        case 2: result = "Yabancı Dil Sınavı"; break;
        case 3: result = "Mülakat"; break;
        case 4: result = "Diploma Lisans"; break;
        case 5: result = "Diploma Yüksek Lisans"; break;
        case 6: result = "Bilim Sınavı"; break;
        case 7: result = "Türkçe Sınavı"; break;
        case 8: result = "Yabancı Uyruklu Sınavları"; break;
        case 9: result = "Lisans - Yüksek Lisans Diploma Notu"; break;
        case 10: result = "Mühendislik Tamamlama"; break;
        case 11: result = "Özel Yetenek Sınavı"; break;
        case 12: result = "Güzel Sanatlar Yetenek Sınavı"; break;
        case 13: result = "İngilizce Sınavı"; break;
        case 14: result = "Almanca Sınavı"; break;
        case 15: result = "Fransızca Sınavı"; break;
        case 16: result = "Arapça Sınavı"; break;
        case 17: result = "Portfolyo Değerlendirmesi"; break;
        case 18: result = "BAİBU ULÖS"; break;
        case 19: result = "Eğitim Fakültesi Özel Yetenek Sınavı Başvurusu"; break;
        case 20: return "Devlet Konservatuvarı Yetenek Sınavı"; break;
    }
    return result;
}

function getSuccessStatusName(statusId) {
    if (currentCultureId() == 2) {
        return $.Enumerable.From(InstituteSuccessStatuses).Any(function (x) { return x.Id == statusId })
            ? $.Enumerable.From(InstituteSuccessStatuses).Where(function (x) { return x.Id == statusId }).FirstOrDefault().engName : "";
    }
    else {
        return $.Enumerable.From(InstituteSuccessStatuses).Any(function (x) { return x.Id == statusId })
            ? $.Enumerable.From(InstituteSuccessStatuses).Where(function (x) { return x.Id == statusId }).FirstOrDefault().Name : "";
    }
}

//EInstituteClass içeriği direk enum karşılığı
function getClassString(_class) {
    var result = "";
    if (_class > 0 && _class < 9) { result = _class.toString(); }
    else {
        switch (parseInt(_class)) {
            case 0: result = "Yabancı Dil Hazırlık"; break;
            case 9: result = "Ders Aşaması"; break;
            case 10: result = "Tez Aşaması"; break;
            case 11: result = "Doktora Yeterlik Aşaması"; break;
            case 12: result = "Lisansüstü Bilimsel Hazırlık"; break;
            case 13: result = "Özel Öğrenci"; break;
            case 14: result = "Proje Aşaması"; break;
            case 15: result = "Türkçe Dil Hazırlık"; break;
            case 16: result = "Lisans Bilimsel Hazırlık"; break;
            case 17: result = "Türkçe Hazırlık"; break;
            case 18: result = "Yabancı Dil Hazırlık"; break;
        }
    }
    return result;
}

//sınıfın manipüle edilmiş hali. //manipülasyon yok kaldırıyoruz.
function getManipulatedClassString(_class, mainEduDegree, prepEduDegree, prepProgramType, prepLangId) {
    var result = _class.toString();
    var isInstitute = mainEduDegree == 10603 || mainEduDegree == 10604 || mainEduDegree == 10605;
    if (_class == 9 && isInstitute)
        result = "Ders Aşaması";
    else if (_class == 10 && isInstitute)
        result = "Tez Aşaması";
    else if (_class == 11 && isInstitute)
        result = "Doktora Yeterlilik";
    else if (_class == 12 && isInstitute)
        result = "Lisansüstü Bilimsel Hazırlık";
    else if (_class == 13)
        result = "Özel Öğrenci";
    else if (_class == 14)
        result = "Proje Aşaması";
    else if (_class == 15)
        result = "Türkçe Dil Hazırlık";
    else if (_class == 16)
        result = "Lisans Bilimsel Hazırlık";
    else if (prepProgramType == 10506)
        result = "Bilimsel Hazırlık";
    else if ((prepEduDegree == 10609) || (prepEduDegree == 10606 && prepLangId == 18801))
        result = "Türkçe Dil Hazırlık";
    else if (prepEduDegree == 10606)
        result = "Yabancı Dil Hazırlık";

    return result;
}

var InstituteSuccessStatuses = [
    { Id: 1, Name: "Kazandı", engName: "Won" },
    { Id: 2, Name: "Yedek", engName: "Replacement" },
    { Id: 3, Name: "Kazanamadı (Mülakat Notu Yetersiz)", engName: "Not Won (Interview Score Not Enough)" },
    { Id: 4, Name: "Kazanamadı (Başarı Notu Yetersiz)", engName: "Not Won (Success Score Not Enough)" },
    { Id: 5, Name: "Kazanamadı", engName: "Not Won" },
    { Id: 6, Name: "Mülakata Girmedi", engName: "Not Entered Interview Score Not Enough" },
    { Id: 7, Name: "Başvuru Reddedildi", engName: "Application Rejected" },
    { Id: 8, Name: "Mülakata Girmedi Başarısız", engName: "Not Attended to Interview, unsuccessful" },
    { Id: 9, Name: "Bilim Sınava Girmedi", engName: "Did not entered The science exam, unsuccessful" },
    { Id: 10, Name: "Bilim Sınavı Yetersiz", engName: "The science exam score not enough" },
    { Id: 11, Name: "Mülakata Girecek", engName: "Will be Interview" },
    { Id: 12, Name: "Türkçe Sınavına Girmedi", engName: "Did not entered The Turkish exam, unsuccessful" },
    { Id: 13, Name: "Türkçe Sınavı Yetersiz", engName: "The Turkish exam score not enough" },
    { Id: 14, Name: "Portfolyo Sınavına Girmedi", engName: "Did not entered The Portfolyo exam, unsuccessful" },
    { Id: 15, Name: "Portfolyo Sınavı Yetersiz", engName: "The Portfolyo exam score not enough" },
    { Id: 16, Name: "Yabancı Dil Sınavına Girmedi", engName: "Did not entered The Foreign Language exam, unsuccessful" },
    { Id: 17, Name: "Yabancı Dil Sınavı Yetersiz", engName: "The Foreign Language exam score not enough" },
    { Id: 18, Name: "Kesin Kayıt Yapmadı", engName: "Not completed regsitration" },
    { Id: 19, Name: "Kazanamadı (Farklı programı kazandı)", engName: "Not Won (You won anothor application)" },
    { Id: 20, Name: "Başvuru Kabul Edildi", engName: "Application Accepted" },
    { Id: 21, Name: "Kazandı (Bilimsel Hazırlık)", engName: "Won, Scientific Preparation" }


];

function getAppliedClassName(id) {
    switch (parseInt(id)) {

        case 99: return "Hazırlık Sınıfı";
        case 1: return "1. Sınıf Güz Dönemi";
        case 2: return "1. Sınıf Bahar Dönemi";
        case 3: return "2. Sınıf Güz Dönemi";
        case 4: return "2. Sınıf Bahar Dönemi";
        case 5: return "3. Sınıf Güz Dönemi";
        case 6: return "3. Sınıf Bahar Dönemi";
        case 7: return "4. Sınıf Güz Dönemi";
        case 8: return "4. Sınıf Bahar Dönemi";
        case 9: return "5. Sınıf Güz Dönemi";
        case 10: return "5. Sınıf Bahar Dönemi";
        case 11: return "6. Sınıf Güz Dönemi";
        case 12: return "6. Sınıf Bahar Dönemi";
    }
    return id;
}

function getMilliStr(id) {
    var milli = "";
    if (id) {
        if (_customerId == 113) {
            switch (id) {
                case 1: milli = "(A Sınıfı) İlk üç derece"; break;
                case 2: milli = "(A Sınıfı) Katılma"; break;
                case 3: milli = "(B Sınıfı) Birinci"; break;
                case 4: milli = "(B Sınıfı) İkinci"; break;
                case 5: milli = "(B Sınıfı) Üçüncü"; break;
                case 6: milli = "(C Sınıfı) Birinci"; break;
                case 7: milli = "(C Sınıfı) İkinci"; break;
                case 8: milli = "(C Sınıfı) Üçüncü"; break;
                case 9: milli = "(B Sınıfı) Katılım"; break;
                case 10: milli = "(C Sınıfı) Katılım"; break;
            }
        }
        else if (_customerId == 102) {
            switch (id) {
                case 1: milli = "A MİLLİ"; break;
                case 2: milli = "B MİLLİ"; break;
                case 3: milli = "C MİLLİ"; break;
                case 4: milli = "2 Yıl ve üzeri tescilli lisansı olanlar"; break;
                case 5: milli = "3 Yıl ve üzeri tescilli lisansı olanlar"; break;
                case 6: milli = "4 Yıl ve üzeri tescilli lisansı olanlar"; break;
                case 11: milli = "5 Yıl ve üzeri tescilli lisansı olanlar"; break;
                case 7: milli = "Spor lisansı olmayan adaylar"; break;
            }

        }
        else {
            switch (id) {
                case 1: milli = "A Milli"; break;
                case 2: milli = "B Milli"; break;
                case 3: milli = "C Milli"; break;
            }
        }
    }
    return milli;
}

//************************************************************************
//*************************************   Enumlar ************************
//************************************************************************

//************************************************************************
//*************************************   Enumsal Combo ******************
//************************************************************************

//verilen lookup tipinde comboBoc doner
function getLookupCombo(lookupListItems, lookupListId, selectedId, thisId, addSelect) {
    var result = "<select id='" + thisId + "' class='form-control input-sm'>";
    if (addSelect) {
        result += "<option value='0'>" + _resx.Select + "</option>";
    }
    if (lookupListItems != nulll && lookupListItems.length > 0 && lookupListId && parseInt(lookupListId) > 0 && $.Enumerable.From(lookupListItems).Any(function (x) { return x.LookupListId == lookupListId })) {
        $.Enumerable.From(lookupListItems).Where(function (x) { return x.LookupListId == lookupListId }).ForEach(function (item) {
            var name = item.Name;

            if (currentCultureId() != 1 && item.Languages != null && $.Enumerable.From(item.Languages).Any(function (x) { return x.CultureId == currentCultureId() })) {
                name = $.Enumerable.From(item.Languages).Where(function (x) { return x.CultureId == currentCultureId() }).FirstOrDefault().Name;
            }
            result += "<option value='" + item.Id + "' " + (selectedId && parseInt(selectedId) == item.Id ? "selected='selected'" : "") + ">" + name + "</option>";
        });
    }
    result += "</select>";
    return result;
}

//verilen limit kadar sayı içeren comboBox doner
function getNumberCombo(itemId, selectedId, limit, dontAddSelect, onchange) {
    var result = "<select id='" + itemId + "' class='form-control input-sm'" + (onchange ? "onchange='" + onchange + "(\"" + itemId + "\")'" : "") + ">";
    if (!dontAddSelect) {
        result += "<option value='0'>" + _resx.Select + "</option>";
    }

    for (var i = 1; i <= limit; i++) {
        result += "<option value='" + i + "' " + (selectedId && parseInt(selectedId) == i ? "selected='selected'" : "") + ">" + i.toString() + "</option>";
    }

    result += "</select>";
    return result;
}

//basvuru basarı durumu comboBox ı doner
function getSuccessStatusCombo(itemId, selectedId, onchange) {
    var result = "<select id='" + itemId + "' class='form-control input-sm' " + (onchange ? "onchange='" + onchange + "(\"" + itemId + "\")'" : "") + ">";
    result += "<option value='0'>" + _resx.Select + "</option>";
    $.Enumerable.From(InstituteSuccessStatuses).ForEach(function (item) {
        result += "<option value='" + item.Id + "' " + (selectedId && selectedId == item.Id ? "selected='selected'" : "") + ">" + item.Name + "</option>";
    });
    result += "</select>";
    return result;
}

//************************************************************************
//*************************************   Enumsal Combo ******************
//************************************************************************


//************************************************************************
//***************************  Yöksis Aktarım Enumları *******************
//************************************************************************
var YoksisBelgeTuru = [
    { Id: 0, Name: "Umuma Mahsus Pasaport" },
    { Id: 1, Name: "Hususi Pasaport" },
    { Id: 2, Name: "Hizmet Pasaport" },
    { Id: 3, Name: "Diplomatik Pasaport" },
    { Id: 4, Name: "Mültecilere Mahsus Seyahat Belgesi" },
    { Id: 5, Name: "Ulusal Kimlik Kartı" },
    { Id: 6, Name: "KKTC Kimlik Kartı" },
    { Id: 7, Name: "Diğer" },
];
function getYoksisStatusName(id) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (parseInt(id)) {
            case 1: result = "Aktif Öğrenci"; break;
            case 2: result = "İzinli/Kayıt Dondurma"; break;
            case 3: result = "Cezalı"; break;
            case 7: result = "Beklemeli"; break;
            case 10: result = "Pasif Öğrenciler (Kayıt Yenilememiş)"; break;
            case 11: result = "Farabi(Giden)"; break;
            case 12: result = "Farabi(Gelen)"; break;
            case 13: result = "Mevlana(Giden)"; break;
            case 14: result = "Mevlana(Gelen)"; break;
            case 15: result = "Erasmus(Giden)"; break;
            case 16: result = "Erasmus(Gelen)"; break;
            case 17: result = "Özel Öğrenci(Giden)"; break;
            case 18: result = "Özel Öğrenci(Gelen)"; break;
            case 19: result = "Diğer değişimler-Yurtdışı (Giden)"; break;
            case 20: result = "Diğer değişimler-Yurtdışı (Gelen)"; break;
            case 21: result = "Kaydı silinen öğrenciler"; break;
        }
    }
    return result;
}
function getYoksisClass(id) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (parseInt(id)) {
            case 1: result = "Hazırlık"; break;
            case 2: result = "1.Sınıf"; break;
            case 3: result = "2.Sınıf"; break;
            case 4: result = "3.Sınıf"; break;
            case 5: result = "4.Sınıf"; break;
            case 6: result = "5.Sınıf"; break;
            case 7: result = "6.Sınıf"; break;
            case 8: result = "İntibak"; break;
            case 9: result = "Ders Aşaması"; break;
            case 10: result = "Tez Aşaması"; break;
            case 11: result = "Doktora Yeterlik"; break;
            case 12: result = "Bilimsel Hazırlık"; break;
            case 13: result = "Özel Öğrenci"; break;
            case 14: result = "Proje Aşaması"; break;
            case 15: result = "Türkçe Dil Hazırlık"; break;
            case 16: result = "Lisans Bilimsel Hazırlık"; break;
        }
    }
    return result;
}
function getYoksisBitStatusName(id, VarYok) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        if (parseInt(id) == 1) {
            if (VarYok) {
                result = "Var";
            }
            else {
                result = "Evet";
            }
        }
        else {
            if (VarYok) {
                result = "Yok";
            }
            else {
                result = "Hayır";
            }
        }
    }
    return result;
}
function getYoksisDOYKM(id) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (parseInt(id)) {
            case 2: result = "Hayır"; break;
            case 3: result = "ÖnLisans"; break;
            case 4: result = "Lisans"; break;
            case 5: result = "Yüksek Lisans"; break;
            case 6: result = "Doktora"; break;
            case 7: result = "Sanatta Yeterlilik"; break;
            case 8: result = "Tıpta Uzmanlık"; break;
            case 9: result = "Diş Hekimliğinde Uzmanlık"; break;
        }
    }
    return result;
}
function getYoksisDisabledName(id) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (parseInt(id)) {
            case 1: result = "Görme Engelliler "; break;
            case 2: result = "İşitme Engelliler "; break;
            case 3: result = "Fiziksel Engelliler"; break;
            case 4: result = "Dil ve Konuşma Problemliler"; break;
            case 5: result = "Dikkat Eksikliği (Hiperaktif)"; break;
            case 6: result = "Psikolojik Problemliler"; break;
            case 7: result = "Zihinsel Engelliler"; break;
            case 8: result = "Öğrenme Güçlüğü"; break;
            case 9: result = "Kronik Sağlık Sorunları"; break;
            case 10: result = "Asperger veya Yüksek Fonksiyonlu Otistik Bireyler"; break;
            case 11: result = "Geçici Yetersizlikleri Olanlar"; break;
            case 12: result = "Diğer "; break;
        }
    }
    return result;
}
function getYoksisLeaveReasonName(id) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (parseInt(id)) {
            case 4: result = "Disiplin cezası"; break;
            case 5: result = "Kendi isteği"; break;
            case 6: result = "Diğer"; break;
            case 8: result = "Vefat"; break;
            case 9: result = "Mezuniyet"; break;
            case 11: result = "Yatay Geçiş - Üniversite İçi"; break;
            case 12: result = "Yatay Geçiş - Üniversite Dışı"; break;
            case 13: result = "Yabancı Dil Hazırlık Sınıfında Başarısızlık"; break;
            case 14: result = "Lisans Programından Önlisans Diploması Alarak Mezuniyet"; break;
            case 15: result = "Zorunlu Yabancı Dil Hazırlık Sınıflarında Başarısız Olan Öğrenci"; break;
            case 16: result = "Farabi"; break;
            case 17: result = "Mevlana"; break;
            case 18: result = "Erasmus"; break;
            case 19: result = "Özel Öğrenci"; break;
            case 20: result = "Diğer Değişimler-Yurtdışı"; break;
            case 21: result = "Denklik Lisans tamamlaması sona eren"; break;
            case 22: result = "İzinli/Kayıt Dondurma"; break;
            case 23: result = "667 sayılı KHK kapsamında"; break;
            case 24: result = "Geçici kayıt (Lise Diploması Olmayanlar) ile kayıtlananların belirtilen tarihe kadar diplomalarını getirememesi"; break;
            case 25: result = "Üniversite/Fakülte/MYO/YO/Bölüm isim değişikliğinden dolayı aktarım"; break;
            case 26: result = "667 KHK kapsamında ÖSYM tarafından yerleştirilen öğrencilerin koordinatör üniversitelerden ilişik kesmeleri"; break;
            case 27: result = "Yatay Geçiş - Üniversite İçi-Ek Madde 1"; break;
            case 28: result = "Yatay Geçiş - Üniversite Dışı-Ek Madde 1"; break;
            case 29: result = "Tezli YüksekLisans Programından Tezsiz YüksekLisans Diploması Alarak Mezuniyet"; break;
            case 30: result = "Sahte Belge Sebebi İle Kayıt İptali"; break;
            case 31: result = "YÖK Kararı ile aktarma"; break;
            case 32: result = "Bakanlar Kurulu kararı ile aktarma"; break;
            case 33: result = "Bilimsel Hazırlık Sınıfında Başarısızlık"; break;
            case 34: result = "Yatay geçişten kendi isteği ile vazgeçme"; break;
            case 35: result = "TEBİB Özel Öğrenci"; break;
            case 36: result = "Gençlik, Spor Hizmet ve Faaliyetlerinde İşbirliği Protokolü"; break;
            case 37: result = "Internal Transfer"; break;
        }
    }
    return result;
}
function getYoksisEntryPointType(id) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (parseInt(id)) {
            case 1: result = "YGS 1"; break;
            case 2: result = "YGS 2"; break;
            case 3: result = "YGS 3"; break;
            case 4: result = "YGS 4"; break;
            case 5: result = "YGS 5"; break;
            case 6: result = "YGS 6"; break;
            case 7: result = "DİL 1"; break;
            case 8: result = "DİL 2"; break;
            case 9: result = "DİL 3"; break;
            case 10: result = "TM 1"; break;
            case 11: result = "TM 2"; break;
            case 12: result = "TM 3"; break;
            case 13: result = "MF 1"; break;
            case 14: result = "MF 2"; break;
            case 15: result = "MF 3"; break;
            case 16: result = "MF 4"; break;
            case 17: result = "TS1"; break;
            case 18: result = "TS2"; break;
            case 19: result = "SAY 1"; break;
            case 20: result = "SAY 2"; break;
            case 21: result = "SÖZ 1"; break;
            case 22: result = "SÖZ 2"; break;
            case 23: result = "EA 1"; break;
            case 24: result = "EA 2"; break;
            case 25: result = "SAT 1 "; break;
            case 26: result = "ACT"; break;
            case 27: result = "Abitur"; break;
            case 28: result = "GCE  A Level Sertifika"; break;
            case 29: result = "DİĞER"; break;
        }
    }
    return result;
}
function getYoksisRecordType(id, recordOriginal = 0) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (parseInt(id)) {
            case 1: result = "ÖSYS"; break;
            case 2: result = "Sınavsız Geçiş"; break;
            case 3: result = "Yatay Geçiş - Kurumiçi"; break;
            case 4: result = "Yatay Geçiş - Kurumlararası-Yurtiçi"; break;
            case 5: result = "DGS"; break;
            case 6: result = "Yetenek Sınavı"; break;
            case 13: result = "Erasmus"; break;
            case 14: result = "Leonardo"; break;
            case 18: result = "Diğer Değişimler-Yurtdışı İşbirliği Protokolü"; break;
            case 19: result = "Özel Öğrenci"; break;
            case 20: result = "Zorunlu Yabancı Dil Hazırlık Sınıflarında Başarısız Olan Öğrencilerin Türkçe Öğretim Yapan Yükseköğretim Programlarına Yerleştirilmeleri"; break;
            case 21: result = "Milli Sporcu"; break;
            case 23: result = "Farabi"; break;
            case 24: result = "KKTC Yerleştirme (YÖK)"; break;
            case 27: result = "Sınavsız İkinci üniversite"; break;
            case 28: result = "Mevlana"; break;
            case 29: result = "Ortak Programdan Diploma Programına Geçiş"; break;
            case 30: result = "Yatay Geçiş - Kurumlararası-Yurtdışı"; break;
            case 31: result = "Türkiye Burslusu"; break;
            case 33: result = "İslam Kalkınma Bankası Burslusu"; break;
            case 35: result = "İkili Anlaşma (Hükümetler arası)"; break;
            case 36: result = "İkili Anlaşma (Üniversiteler arası)"; break;
            case 37: result = "Doktora"; break;
            case 38: result = "Çift Anadal"; break;
            case 39: result = "Sanatta Yeterlilik"; break;
            case 40: result = "KKTC Devlet Burslusu"; break;
            case 43: result = "Denklik Lisans tamamlama programı ile gelen öğrenciler"; break;
            case 45: result = "6353 sayılı Kanun 12.07.2012"; break;
            case 46: result = "Üniversite içi İç Sınav (Galatasaray)"; break;
            case 47: result = "Mühendislik Lisans Tamamlama"; break;
            case 48: result = "TUBİTAK ile Yerleşenler"; break;
            case 53: result = "3804 sayılı Kanun 01.06.1992"; break;
            case 54: result = "3908 sayılı Kanun 12.05.1995"; break;
            case 55: result = "4111 sayılı Kanun 12.06.1995"; break;
            case 56: result = "4305 sayılı Kanun 18.08.1997"; break;
            case 57: result = "4584 sayılı Kanun 28.06.2000"; break;
            case 58: result = "5316 sayılı Kanun 18.03.2005"; break;
            case 59: result = "5806 sayılı Kanun 22.10.2008"; break;
            case 60: result = "6111 sayılı Kanun 25.02.2011"; break;
            case 61: result = "Yüksek Lisans"; break;
            case 62: result = "ÖYP"; break;
            case 63: result = "Bütünleşik Doktora"; break;
            case 64:
                switch (parseInt(recordOriginal)) {
                    case 20709: result = "Tekrardan aynı programa Kayıt (AGNO)"; break;
                    case 20710: result = "Tekrardan aynı programa Kayıt (Af)"; break;
                    case 20711: result = "Tekrardan aynı programa Kayıt (Ek Madde-1)"; break;
                    default: result = "Yatay Geçiş Ek Madde-1"; break;
                }
                break;
            case 65: result = "Mütabakat zabtı / Uluslararası ikili anlaşmalar (Afganistan, Libya, Suudi Arabistan, Yemen hükümet burslusu)"; break;
            case 66: result = "Uluslararası İlahiyat Projesi"; break;
            case 67: result = "Yurt dışından kabul edilen öğrenci kontenjanlarına başvurup kendi imkanlarıyla eğitim almak isteyen öğrenci "; break;
            case 69: result = "Sınavsız Dikey Geçiş"; break;
            case 70: result = "Yatay Geçiş Ek Madde-2"; break;
            case 71: result = "YÖK Kararı ile aktarma"; break;
            case 72: result = "6569 Sayılı Kanun 26.11.2014"; break;
            case 73: result = "YÖK Polis Akademisi Öğrencileri Yerleştirme"; break;
            case 74: result = "Sağlık Alanında Lisans Tamamlama"; break;
            case 75: result = "Araştırma Görevlisi"; break;
            case 76: result = "YÖS-Af ile Gelenler"; break;
            case 77: result = "Türkiye Burslusu-Af ile Gelenler"; break;
            case 78: result = "Yurtdışı üniversitelerine ÖSYS dışı yerleştirme (KKTC üniversiteleri, Hoca Ahmet Yesevi vb.)"; break;
            case 79: result = "667 sayılı KHK kapsamında (Önlisans veya Lisans)"; break;
            case 80: result = "667 sayılı KHK kapsamında (Yükseklisans)"; break;
            case 81: result = "Geçici kayıt (Lise Diploması Olmayanlar)"; break;
            case 82: result = "3511 Sayılı Kanun 10.12.1988"; break;
            case 83: result = "3248 Sayılı Kanun 25.12.1985"; break;
            case 84: result = "667 sayılı KHK kapsamında kapatılan vakıf yükseköğretim kurumları öğrencilerinin ÖSYM Tarafından Yerleştirilmesi"; break;
            case 85: result = "Yatay Geçiş ile ayrılan ve sonradan geri dönüş yaparak tekrar kayıt olan öğrenciler"; break;
            case 86: result = "Mühendislik Lisans Tamamlama - Yatay Geçiş"; break;
            case 87: result = "667 KHK kapsamında Kapatılan Yükseköğretim Kurumları Öğrencilerinin Özel Öğrenci Olarak Kayıtlanması"; break;
            case 88: result = "669 KHK kapsamında Farklı Bir Yükseköğretim Kurumuna Aktarılan Askeri Öğrencilerin Kayıtlanması (Mezunlar)"; break;
            case 89: result = "44. Madde ile Eğitimine Geri Dönen Öğrenciler"; break;
            case 90: result = "669 KHK kapsamında ÖSYM tarafından yerleştirilen Askeri Lise Öğrencilerin Kayıtlanması ALÜGS"; break;
            case 91: result = "667 KHK kapsamında Kapatılan Yükseköğretim Kurumları Yabancı Kontenjanından Kayıtlanan Öğrencilerinin Kayıtlanması"; break;
            case 92: result = "669 KHK kapsamında Kapatılan Askeri Yükseköğretim Kurumları Öğrencilerinin YÖK tarafından yerleştirilerek Kayıtlanması"; break;
            case 93: result = "677 KHK Yüksek Lisans, Doktora Öğrenci yerleştirmeleri"; break;
            case 94: result = "100/2000 Doktora Bursu"; break;
            case 95: result = "Lisans Tamamlama"; break;
            case 96: result = "Gerekli çalışmalarını kapatılan üniversitede başarıyla tamamlayarak mezun olan öğrenciler"; break;
            case 97: result = "2984 Sayılı Kanun 04.11.1981"; break;
            case 98: result = "Üniversitelerarası Giriş İmtihanı"; break;
            case 99: result = "3713 Özel Öğrenci Statüsü"; break;
            case 100: result = "Diğer yükseköğretim kurumlarından yatay geçiş"; break;
            case 101: result = "Öncelikli Alanlar Araştırma Görevlileri"; break;
            case 102: result = "Hazırlık sınıfında 2 yıl başarısız olup ilişiği kesildikten sonra 3 sınav hakkından birinde başarılı olan öğrencinin aynı programa tekrar kayıt olması"; break;
            case 103: result = "ASELSAN Protokolü ile yerleşen öğrenci"; break;
            case 104: result = "TEBİB ÖZel Öğrenci"; break;
            case 105: result = "Gençlik, Spor Hizmet ve Faaliyetlerinde İşbirliği Protokolü ile yerleşen öğrenci"; break;
            case 106: result = "Denklik Belgesi olmadan Tanınırlık Belgesi ile Kayıt"; break;
            case 107: result = "Internal Transfer"; break;
            case 108: result = "YÖK Makedonya Burslusu"; break;
            case 109: result = "YÖK Kosova Burslusu"; break;
            case 110: result = "YÖK Arnavutluk Burslusu"; break;
            case 111: result = "Yüksek Lisans (Yurtdışı kontenjan)"; break;
            case 112: result = "Doktora (Yurtdışı kontenjan)"; break;
            case 113: result = "Bütünleşik Doktora (Yurtdışı kontenjan)"; break;
            case 114: result = "Sanatta Yeterlilik (Yurtdışı kontenjan)"; break;
            case 115: result = "Somali Uyruklu Öğrenciler (03.05.2017 tarihli resmi yazı ile Sağlık Bilimleri Üniversitesine verilen izin)"; break;
            case 116: result = "Klasik Yerleşen (Uluslararası Saraybosna Üniversitesi)"; break;
            case 117: result = "Eşdeğer Sınav ile Yerleşen Öğrenciler (Uluslararası Saraybosna Üniversitesi)"; break;
            case 118: result = "Koşullu Yerleşen Öğrenciler (Uluslararası Saraybosna Üniversitesi)"; break;
            case 119: result = "Eşdeğer Sınav ile Koşullu Yerleşen Öğrenciler (Uluslararası Saraybosna Üniversitesi)"; break;
            case 120: result = "YÖKSİS'e henüz entegre olamayan yurtiçi yükseköğretim kurumlarından yatay geçiş (TSK, GATA, Polis Akademisi vb)"; break;
            case 121: result = "Bütünleşik Sanatta Yeterlilik (Yurtiçi kontenjan)"; break;
            case 122: result = "Bütünleşik Sanatta Yeterlilik (Yurtdışı kontenjan)"; break;
            case 181: result = "06 Şubat 2023 Depremi Nedeniyle Özel Öğrencilik (YÖK Kararı)"; break;
            case 182: result = "06 Şubat 2023 Depremi Nedeniyle Öğretmenlik Uygulaması 2 dersi için Özel Öğrencilik (YÖK Kararı)"; break;
            case 183: result = "06 Şubat 2023 Depremi Nedeniyle Öğretmenlik uygulaması 2 dersi için Özel Öğrencilik"; break;
        }
    }
    return result;
}
function getYoksisHazirlikSinifiOkudumu(id) {
    var result = "";
    if (id != undefined && id != "" && parseInt(id) > 0) {
        result = id.toString();
        switch (id) {
            case 1: result = "Evet"; break;
            case 2: result = "Hayır"; break;
            case 3: result = "Muaf"; break;
            case 4: result = "Okuyor"; break;
        }
    }
    return result;
}
function getYoksisRestCezaId(id) {
    var result = "";
    if (id && parseInt(id) > 0) {
        result = id.toString();
        switch (id) {
            case 1: result = "Uyarma"; break;
            case 2: result = "Kınama"; break;
            case 3: result = "Yükseköğretim Kurumundan bir haftadan bir aya kadar uzaklaştırma"; break;
            case 4: result = "Yükseköğretim Kurumundan bir veya iki yarıyıl için uzaklaştırma"; break;
            case 5: result = "Yükseköğretim Kurumundan Çıkarılma"; break;
            case 6: result = "Hükümlü/Tutuklu"; break;
            case 7: result = "Yükseköğretim Kurumundan bir hafta uzaklaştırma"; break;
            case 8: result = "Yükseköğretim Kurumundan bir ay uzaklaştırma"; break;
            case 9: result = "Yükseköğretim Kurumundan bir yarıyıl uzaklaştırma"; break;
            case 10: result = "Yükseköğretim Kurumundan iki yarıyıl uzaklaştırma"; break;
            case 11: result = "Adli yargı hükmünün beklenilmesi ve adli yargı hükmü kesinleşene kadar üniversiteden uzaklaştırılması"; break;
        }
    }
    return result;
}
function getTeyitOgrenciDurum(id) {
    var result = "";
    if (id && parseInt(id) > 0) {
        result = id.toString();
        switch (id) {
            case 1: result = "Übysde olup Yöksiste Olmayan Öğrenci"; break;
            case 2: result = "Yöksiste olup Übys Sisteminde Olmayan Öğrenci"; break;
            case 3: result = "Öğrencinin Übys ve Yöksis durumları birbirinden farklıdır"; break;
            case 4: result = "Öğrencinin Yöksis üzerinde aynı birim için birden fazla kaydı bulunmaktadır"; break;
        }
    }
    return result;
}
function getYoksisBelgeTuru(id) {
    var result = "";
    if (id && parseInt(id) > 0) {
        result = id.toString();
        switch (id) {
            case 0: result = "Umuma Mahsus Pasaport"; break;
            case 1: result = "Hususi Pasaport"; break;
            case 2: result = "Hizmet Pasaport"; break;
            case 3: result = "Diplomatik Pasaport"; break;
            case 4: result = "Mültecilere Mahsus Seyahat Belgesi"; break;
            case 5: result = "Ulusal Kimlik Kartı"; break;
            case 6: result = "Diğer"; break;
        }
    }
    return result;
}
function getYoksisBelgeTuruCombo(itemId, selectedId, onchange) {
    var result = "<select id='" + itemId + "' class='form-control input-sm' " + (onchange ? "onchange='" + onchange + "(\"" + itemId + "\")'" : "") + ">";
    result += "<option value=''>" + _resx.Select + "</option>";
    $.Enumerable.From(YoksisBelgeTuru).ForEach(function (item) {
        result += "<option value='" + item.Id + "' " + (selectedId && selectedId == item.Id ? "selected='selected'" : "") + ">" + item.Name + "</option>";
    });
    result += "</select>";
    return result;
}
//************************************************************************
//***************************  Yöksis Aktarım Enumları *******************
//************************************************************************



//************************************************************************
//***************************  Yöksis Asal Enumları **********************
//************************************************************************
function getTabloName(id, tabloNo) {
    var res = "";
    if (id && !isNaN(id) && parseInt(id) > 0) {
        var items = [];
        switch (tabloNo) {
            case 1: items = getErtelemeSebepleriTablo1(); break;
            case 2: items = getErtelemeIptalSebepleriTablo2(); break;
            case 3: items = getSureUzatimSebepleriTablo3(); break;
            case 4: items = getRedSebepleriTablo4(); break;
        }
        var ras = $.Enumerable.From(items).FirstOrDefault(null, function (x) { return x.Id == id });
        if (ras != null) {
            res = ras.Name;
        }
        else { res = id.toString() + " (Bulunamadı)"; }
    }
    return res;
}
//ERTELEME_TEKLIF_NEDENLERI
function getErtelemeSebepleriTablo1(id) {
    var result = [];
    result.push({ Id: 501, Name: "YENİ KAYIT", Code: "10601,10602" });
    result.push({ Id: 502, Name: "AF KANUNU", Code: "10601,10602" });
    result.push({ Id: 503, Name: "UZATMA", Code: "10601,10602" });
    result.push({ Id: 504, Name: "YATAY GEÇİŞ", Code: "10601,10602" });
    result.push({ Id: 505, Name: "DİKEY GEÇİŞ", Code: "10601,10602" });
    result.push({ Id: 506, Name: "İKİ YIL ÜSTÜSTE SINIFTA KALDIKTAN SONRA BİR ÜST SINIFA GEÇENLER", Code: "10601,10602" });
    result.push({ Id: 507, Name: "DEVAM", Code: "10601,10602" });
    result.push({ Id: 508, Name: "MAHKEME KARARI", Code: "10601,10602" });
    result.push({ Id: 509, Name: "AZAMİ ÖĞRENİM SÜRESİ SONRASI", Code: "10601,10602" });
    result.push({ Id: 510, Name: "YENİ KAYIT (LİSE)", Code: "10601,10602" });
    result.push({ Id: 511, Name: "UZATMA (LİSE)", Code: "10601,10602" });
    result.push({ Id: 901, Name: "YURT İÇİ YÜKSEK LİSANS (TEZLİ)", Code: "10603,10604,10605" });
    result.push({ Id: 902, Name: "ORTA ÖĞRETİM ALAN ÖĞRETMENLİĞİ TEZSİZ YÜKSEK LİSANS", Code: "10603,10604,10605" });
    result.push({ Id: 903, Name: "YURT İÇİ DOKTORA (YÜKSEK LİSANS DERECESİ İLE)", Code: "10603,10604,10605" });
    result.push({ Id: 904, Name: "YURT İÇİ SANATTA YETERLİK (YÜKSEK LİSANS DERECESİ İLE)", Code: "10603,10604,10605" });
    result.push({ Id: 905, Name: "YURT İÇİ DİL ÖĞRENİMİ", Code: "10603,10604,10605" });
    result.push({ Id: 906, Name: "YURT İÇİ BİLİMSEL HAZIRLIK", Code: "10603,10604,10605" });
    result.push({ Id: 907, Name: "YURT İÇİ DOKTORA (LİSANS DERECESİ İLE)", Code: "10603,10604,10605" });
    result.push({ Id: 908, Name: "YURT İÇİ SANATTA YETERLİK (LİSANS DERECESİ İLE)", Code: "10603,10604,10605" });
    result.push({ Id: 909, Name: "YURT İÇİ YÜKSEK LİSANS (TEZSİZ)", Code: "10603,10604,10605" });
    result.push({ Id: 910, Name: "YURT İÇİ YÜKSEK LİSANS YENİ (TEZSİZ)", Code: "10603,10604,10605" });
    result.push({ Id: 911, Name: "YURT İÇİ DOKTORA YENİ  (LİSANS DERECESİ İLE)", Code: "10603,10604,10605" });
    result.push({ Id: 913, Name: "YURT İÇİ SANATTA YETERLİK YENİ (LİSANS DERECESİ İLE)", Code: "10603,10604,10605" });
    result.push({ Id: 914, Name: "UZATMA", Code: "10603,10604,10605" });
    result.push({ Id: 1301, Name: "TUS", Code: "TUS" });
    result.push({ Id: 1302, Name: "ADLİ TIP", Code: "TUS" });
    result.push({ Id: 1303, Name: "ADLİ TIP-TOKSİKOLOJİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1304, Name: "ANATOMİ", Code: "TUS" });
    result.push({ Id: 1305, Name: "AİLE HEKİMLİĞİ", Code: "TUS" });
    result.push({ Id: 1306, Name: "ANESTEZİYOLOJİ VE REANİMASYON", Code: "TUS" });
    result.push({ Id: 1307, Name: "ANESTEZİYOLOJİ VE REANİMASYON -ALGOLOJİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1308, Name: "ASKERİ SAHRA HEKİMLİĞİ", Code: "TUS" });
    result.push({ Id: 1309, Name: "BEYİN VE SİNİR CERRAHİSİ", Code: "TUS" });
    result.push({ Id: 1310, Name: "ÇOCUK CERRAHİSİ", Code: "TUS" });
    result.push({ Id: 1311, Name: "ÇOCUK CERRAHİSİ-COCUK ÜROLOJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1312, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI", Code: "TUS" });
    result.push({ Id: 1313, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK KARDİYOLOJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1314, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK METABOLİZME HST. YAN DALI", Code: "TUS" });
    result.push({ Id: 1315, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ENDOKRİNOLOJİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1316, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK HEMATOLOJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1317, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK NEFROLOJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1318, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK NÖROLOJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1319, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ALERJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1320, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ONKOLOJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1321, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK GASTRO YAN DALI", Code: "TUS" });
    result.push({ Id: 1322, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK HEPATOLOJİ VE BESLENME YAN DALI", Code: "TUS" });
    result.push({ Id: 1323, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ENFEKSİYON HST. YAN DALI", Code: "TUS" });
    result.push({ Id: 1324, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK NEONATOLOJİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1325, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK GENETİK YAN DALI", Code: "TUS" });
    result.push({ Id: 1326, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK GÖGÜS HST. YAN DALI", Code: "TUS" });
    result.push({ Id: 1327, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK İMMÜNOLOJİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1328, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK YOGUN BAKIM YAN DALI", Code: "TUS" });
    result.push({ Id: 1329, Name: "ÇOCUK PSİKİYATRİSİ", Code: "TUS" });
    result.push({ Id: 1330, Name: "DERMATOLOJİ", Code: "TUS" });
    result.push({ Id: 1331, Name: "ENFEKSİYON HASTALIKLARI", Code: "TUS" });
    result.push({ Id: 1332, Name: "EMBRİYOLOJİ VE HİSTOLOJİ", Code: "TUS" });
    result.push({ Id: 1333, Name: "FİZİKSEL TIP VE REHABİLİTASYON", Code: "TUS" });
    result.push({ Id: 1334, Name: "FİZİKSEL TIP VE REHABİLİTASYON-RAMOTOLOJİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1335, Name: "FİZYOLOJİ", Code: "TUS" });
    result.push({ Id: 1336, Name: "GENEL CERRAHİ", Code: "TUS" });
    result.push({ Id: 1337, Name: "GENEL CERRAHİ-GASTROENTOLOJİ CERRAHİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1338, Name: "GÖĞÜS CERRAHİSİ", Code: "TUS" });
    result.push({ Id: 1339, Name: "GÖĞÜS HASTALIKLARI", Code: "TUS" });
    result.push({ Id: 1340, Name: "GÖĞÜS HASTALIKLARI-ALERJİK GÖGÜS HST.YAN DALI", Code: "TUS" });
    result.push({ Id: 1341, Name: "GÖĞÜS HASTALIKLARI-YOGUN BAKIM YAN DALI", Code: "TUS" });
    result.push({ Id: 1342, Name: "GÖZ HASTALIKLARI", Code: "TUS" });
    result.push({ Id: 1343, Name: "HALK SAĞLIĞI", Code: "TUS" });
    result.push({ Id: 1344, Name: "HALK SAĞLIĞI-EPİDEMİYOLOJİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1345, Name: "HALK SAĞLIĞI-ÇEVRE SAĞLIĞI YAN DALI", Code: "TUS" });
    result.push({ Id: 1346, Name: "HALK SAĞLIĞI-İŞYERİ HEKİMLİĞİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1347, Name: "HALK SAĞLIĞI-OKUL HEKİMLİĞİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1348, Name: "HAVA VE UZAY HEKİMLİĞİ", Code: "TUS" });
    result.push({ Id: 1349, Name: "İÇ HASTALIKLARI", Code: "TUS" });
    result.push({ Id: 1350, Name: "İÇ HASTALIKLARI-ALERJİ HST. YAN DALI", Code: "TUS" });
    result.push({ Id: 1351, Name: "İÇ HASTALIKLARI-Endokrinoloji ve Metabolizma Hst. YAN DALI", Code: "TUS" });
    result.push({ Id: 1352, Name: "İÇ HASTALIKLARI-Gastroenteroloji. YAN DALI", Code: "TUS" });
    result.push({ Id: 1353, Name: "İÇ HASTALIKLARI-Nefroloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1354, Name: "İÇ HASTALIKLARI-Romatoloji. YAN DALI", Code: "TUS" });
    result.push({ Id: 1355, Name: "İÇ HASTALIKLARI-İş ve Meslek Hst. YAN DALI", Code: "TUS" });
    result.push({ Id: 1356, Name: "İÇ HASTALIKLARI-İmmünoloji, YAN DALI", Code: "TUS" });
    result.push({ Id: 1357, Name: "İÇ HASTALIKLARI-Hematoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1358, Name: "İÇ HASTALIKLARI- Geriatri YAN DALI", Code: "TUS" });
    result.push({ Id: 1359, Name: "İÇ HASTALIKLARI-Tıbbi Onkoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1360, Name: "İÇ HASTALIKLARI-Yoğun BakımYAN DALI", Code: "TUS" });
    result.push({ Id: 1361, Name: "KADIN HASTALIKLARI VE DOĞUM", Code: "TUS" });
    result.push({ Id: 1362, Name: "KADIN HASTALIKLARI VE DOĞUM-Üreme Endokrinolojisi ve İnfertilite YAN DALI", Code: "TUS" });
    result.push({ Id: 1363, Name: "KADIN HASTALIKLARI VE DOĞUM-Perinatoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1364, Name: "KALP VE DAMAR CERRAHİSİ", Code: "TUS" });
    result.push({ Id: 1365, Name: "KALP VE DAMAR CERRAHİSİ-Çocuk Kalp ve Damar Cerrahisi YAN DALI", Code: "TUS" });
    result.push({ Id: 1366, Name: "KARDİYOLOJİ", Code: "TUS" });
    result.push({ Id: 1367, Name: "KULAK-BURUN-BOĞAZ HASTALIKLARI", Code: "TUS" });
    result.push({ Id: 1368, Name: "NÖROLOJİ", Code: "TUS" });
    result.push({ Id: 1369, Name: "NÜKLEER TIP", Code: "TUS" });
    result.push({ Id: 1370, Name: "ORTOPEDİ VE TRAVMATOLOJİ", Code: "TUS" });
    result.push({ Id: 1371, Name: "ORTOPEDİ VE TRAVMATOLOJİ-EL CERRAHİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1372, Name: "PSİKİYATRİ", Code: "TUS" });
    result.push({ Id: 1373, Name: "PLASTİK VE REKONSTRÜKTİF VE ESTETİK CERRAHİSİ", Code: "TUS" });
    result.push({ Id: 1374, Name: "PLASTİK VE REKONSTRÜKTİF VE ESTETİK CERRAHİSİ-EL CERRAHİSİ YAN DALI", Code: "TUS" });
    result.push({ Id: 1375, Name: "RADYASYON ONKOLOJİSİ", Code: "TUS" });
    result.push({ Id: 1376, Name: "RADYOLOJİ", Code: "TUS" });
    result.push({ Id: 1377, Name: "RADYOLOJİ-Nöroradyoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1378, Name: "RADYOLOJİ-Girişimsel Radyoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1379, Name: "RADYOLOJİ-Pediyatrik RadyolojiYAN DALI", Code: "TUS" });
    result.push({ Id: 1380, Name: "SPOR HEKİMLİĞİ", Code: "TUS" });
    result.push({ Id: 1381, Name: "SUALTI HEKİMLİĞİ VE HİPERBARİK TIP", Code: "TUS" });
    result.push({ Id: 1382, Name: "TIBBİ BİYOKİMYA", Code: "TUS" });
    result.push({ Id: 1383, Name: "TIBBİ FARMAKOLOJİ", Code: "TUS" });
    result.push({ Id: 1384, Name: "TIBBİ FARMAKOLOJİ-Toksikoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1385, Name: "TIBBİ GENETİK", Code: "TUS" });
    result.push({ Id: 1386, Name: "TIBBİ GENETİK-Klinik Sitogenetik YAN DALI", Code: "TUS" });
    result.push({ Id: 1387, Name: "TIBBİ GENETİK-Klinik Moleküler Genetik YAN DALI", Code: "TUS" });
    result.push({ Id: 1388, Name: "TIBBİ GENETİK-Klinik Genetik YAN DALI", Code: "TUS" });
    result.push({ Id: 1389, Name: "TIBBİ MİKROBİYOLOJİ", Code: "TUS" });
    result.push({ Id: 1390, Name: "TIBBİ MİKROBİYOLOJİ-Tıbbi Parazitoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1391, Name: "TIBBİ MİKROBİYOLOJİ- Viroloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1392, Name: "TIBBİ MİKROBİYOLOJİ-İmmünoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1393, Name: "TIBBİ MİKROBİYOLOJİ-Mikoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1394, Name: "TIBBİ PATOLOJİ", Code: "TUS" });
    result.push({ Id: 1395, Name: "TIBBİ PATOLOJİ-Sitopatoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1396, Name: "TIBBİ PATOLOJİ-Dermatopatoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1397, Name: "TIBBİ PATOLOJİ-Nöropatoloji YAN DALI", Code: "TUS" });
    result.push({ Id: 1398, Name: "ÜROLOJİ", Code: "TUS" });
    result.push({ Id: 1399, Name: "ÜROLOJİ-Çocuk Ürolojisi YAN DALI", Code: "TUS" });
    result.push({ Id: 13100, Name: "ÜROLOJİ- Androloji YAN DALI", Code: "TUS" });
    result.push({ Id: 13101, Name: "YURTİÇİ DOKTORA", Code: "TUS" });
    result.push({ Id: 13102, Name: "ACİL TIP (YENİ)", Code: "TUS" });
    result.push({ Id: 13103, Name: "ADLİ TIP (YENİ)", Code: "TUS" });
    result.push({ Id: 13104, Name: "ADLİ TIP-TOKSİKOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13105, Name: "AĞIZ, YÜZ VE ÇENE CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13106, Name: "DİŞ HEKİMLERİ İÇİN AĞIZ, DİŞ VE ÇENE CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13107, Name: "DİŞ HEKİMLERİ İÇİN ENDODONTİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13108, Name: "DİŞ HEKİMLERİ İÇİN ORTODONTİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13109, Name: "DİŞ HEKİMLERİ İÇİN PEDODONTİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13110, Name: "DİŞ HEKİMLERİ İÇİN PERİODONTOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13111, Name: "DİŞ HEKİMLERİ İÇİN PROTETİK DİŞ TEDAVİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13112, Name: "ANATOMİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13113, Name: "AİLE HEKİMLİĞİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13114, Name: "ANESTEZİYOLOJİ VE REANİMASYON (YENİ)", Code: "TUS" });
    result.push({ Id: 13115, Name: "ANESTEZİYOLOJİ VE REANİMASYON -ALGOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13116, Name: "ANESTEZİYOLOJİ VE REANİMASYON -YOĞUN BAKIM YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13117, Name: "ASKERİ SAĞLIK HİZMETLERİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13118, Name: "BEYİN VE SİNİR CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13119, Name: "ÇOCUK CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13120, Name: "ÇOCUK CERRAHİSİ-COCUK ÜROLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13121, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI (YENİ)", Code: "TUS" });
    result.push({ Id: 13122, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK KARDİYOLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13123, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK METABOLİZME HST. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13124, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ENDOKRİNOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13125, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK HEMATOLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13126, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK NEFROLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13127, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK NÖROLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13128, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ALERJİ HAST. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13129, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ONKOLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13130, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK GASTRO YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13131, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ENFEKSİYON HST. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13132, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK NEONATOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13133, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK GENETİK YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13134, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK GÖGÜS HST. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13135, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK İMMÜNOLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13136, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK YOGUN BAKIM YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13137, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK KALP-DAMAR CERR. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13138, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK RADYOLOJİSİ. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13139, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK RAMATALOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13140, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ÜROLOJİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13141, Name: "ÇOCUK PSİKİYATRİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13142, Name: "DERMATOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13143, Name: "DERMATOLOJİ -İMMÜNOLOJİ VE ALERJİ HASTALIKLARI (YENİ) ", Code: "TUS" });
    result.push({ Id: 13144, Name: "ENFEKSİYON HASTALIKLARI VE KLİNİK MİKROBİYOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13145, Name: "ENFEKSİYON HAST.VE KLİNİK MİKROBİYOLOJİ-YOĞUN BAKIM YAN DALI(YENİ) ", Code: "TUS" });
    result.push({ Id: 13146, Name: "FİZİKSEL TIP VE REHABİLİTASYON (YENİ)", Code: "TUS" });
    result.push({ Id: 13147, Name: "FİZİKSEL TIP VE REHABİLİTASYON-RAMOTOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13148, Name: "FİZİKSEL TIP VE REHABİLİTASYON-ALGOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13149, Name: "FİZYOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13150, Name: "GENEL CERRAHİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13151, Name: "GENEL CERRAHİ-YOĞUN BAKIM YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13152, Name: "GENEL CERRAHİ-GASTROENTOLOJİ CERRAHİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13153, Name: "GENEL CERRAHİ-CERRAHİ ONKOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13154, Name: "GENEL CERRAHİ-HARP CERRAHİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13155, Name: "GENEL CERRAHİ-PERİFORİK DAMAR CERRAHİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13156, Name: "GÖĞÜS CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13157, Name: "GÖĞÜS HASTALIKLARI (YENİ)", Code: "TUS" });
    result.push({ Id: 13158, Name: "GÖĞÜS HASTALIKLARI-İMMÜNOLOJİ VE ALERJİ HST.YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13159, Name: "GÖĞÜS HASTALIKLARI-YOGUN BAKIM YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13160, Name: "GÖĞÜS HASTALIKLARI-İŞ VE MESLEK HASTALIKLARI YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13161, Name: "GÖZ HASTALIKLARI (YENİ)", Code: "TUS" });
    result.push({ Id: 13162, Name: "HALK SAĞLIĞI (YENİ)", Code: "TUS" });
    result.push({ Id: 13163, Name: "HALK SAĞLIĞI-EPİDEMİYOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13164, Name: "HALK SAĞLIĞI-ÇEVRE SAĞLIĞI YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13165, Name: "HALK SAĞLIĞI-İŞ VE MESLEK HASTALIKLARI YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13166, Name: "HAVA VE UZAY HEKİMLİĞİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13167, Name: "HİSTOLOJİ VE EMBRİYOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13168, Name: "İÇ HASTALIKLARI (YENİ)", Code: "TUS" });
    result.push({ Id: 13169, Name: "İÇ HASTALIKLARI-ALERJİ HST. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13170, Name: "İÇ HASTALIKLARI-ENDOKRİNOLOJİ VE METABOLİZMA HST. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13171, Name: "İÇ HASTALIKLARI-GASTROENTEROLOJİ. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13172, Name: "İÇ HASTALIKLARI-NEFROLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13173, Name: "İÇ HASTALIKLARI-ROMATOLOJİ. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13174, Name: "İÇ HASTALIKLARI-İŞ VE MESLEK HAST. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13175, Name: "İÇ HASTALIKLARI-İMMÜNOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13176, Name: "İÇ HASTALIKLARI-HEMATOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13177, Name: "İÇ HASTALIKLARI-GERİATRİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13178, Name: "İÇ HASTALIKLARI-TIBBİ ONKOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13179, Name: "İÇ HASTALIKLARI-YOĞUN BAKIM YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13180, Name: "KADIN HASTALIKLARI VE DOĞUM (YENİ)", Code: "TUS" });
    result.push({ Id: 13181, Name: "KADIN HAST. VE DOĞUM-JİNEKOLOJİK ONKOLOJİ CERR. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13182, Name: "KADIN HASTALIKLARI VE DOĞUM-PERİNATOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13183, Name: "KALP VE DAMAR CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13184, Name: "KALP VE DAMAR CERRAHİSİ-ÇOÇUK KALP VE DAMAR CERR. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13185, Name: "KARDİYOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13186, Name: "KULAK-BURUN-BOĞAZ HASTALIKLARI (YENİ)", Code: "TUS" });
    result.push({ Id: 13187, Name: "NÖROLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13188, Name: "NÖROLOJİ-YOĞUN BAKIM YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13189, Name: "NÖROLOJİ-ALGOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13190, Name: "NÖROLOJİ-KLİNİK NÖROFİZYOLOJİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13191, Name: "NÜKLEER TIP (YENİ)", Code: "TUS" });
    result.push({ Id: 13192, Name: "ORTOPEDİ VE TRAVMATOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13193, Name: "ORTOPEDİ VE TRAVMATOLOJİ-EL CERRAHİSİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13194, Name: "PSİKİYATRİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13195, Name: "PSİKİYATRİ-ASKERİ PSİKİYATRİ YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13196, Name: "PLASTİK VE REKONSTRÜKTİF VE ESTETİK CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13197, Name: "PLASTİK VE REKONSTRÜKTİF VE ESTETİK CERR.-EL CERR. YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13198, Name: "RADYASYON ONKOLOJİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13199, Name: "RADYOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13200, Name: "RADYOLOJİ-Nöroradyoloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13201, Name: "RADYOLOJİ-Girişimsel Radyoloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13202, Name: "RADYOLOJİ-Pediyatrik RadyolojiYAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13203, Name: "SPOR HEKİMLİĞİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13204, Name: "SUALTI HEKİMLİĞİ VE HİPERBARİK TIP (YENİ)", Code: "TUS" });
    result.push({ Id: 13205, Name: "TIBBİ BİYOKİMYA (YENİ)", Code: "TUS" });
    result.push({ Id: 13206, Name: "TIBBİ EKOLOJİ VE HİDROKLİMATOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13207, Name: "TIBBİ FARMAKOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13208, Name: "TIBBİ FARMAKOLOJİ-Toksikoloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13209, Name: "TIBBİ GENETİK (YENİ)", Code: "TUS" });
    result.push({ Id: 13210, Name: "TIBBİ GENETİK-Klinik Sitogenetik YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13211, Name: "TIBBİ GENETİK-Klinik Moleküler Genetik YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13212, Name: "TIBBİ GENETİK-Klinik Genetik YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13213, Name: "TIBBİ MİKROBİYOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13214, Name: "TIBBİ MİKROBİYOLOJİ-Tıbbi Parazitoloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13215, Name: "TIBBİ MİKROBİYOLOJİ- Viroloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13216, Name: "TIBBİ MİKROBİYOLOJİ-İmmünoloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13217, Name: "TIBBİ MİKROBİYOLOJİ-Mikoloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13218, Name: "TIBBİ PATOLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13219, Name: "TIBBİ PATOLOJİ-Sitopatoloji YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13220, Name: "ÜROLOJİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13221, Name: "ÜROLOJİ-Çocuk Ürolojisi YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13222, Name: "ACİL TIP", Code: "TUS" });
    result.push({ Id: 13223, Name: "ÇOCUK SAĞLIĞI VE HASTALIKLARI-ÇOCUK ACİL YAN DALI (YENİ)", Code: "TUS" });
    result.push({ Id: 13224, Name: "AĞIZ, DİŞ VE ÇENE CERRAHİSİ (YENİ)", Code: "TUS" });
    result.push({ Id: 13225, Name: "DİŞ HEKİMLERİ İÇİN AĞIZ, DİŞ VE ÇENE RADYOLOJİSİ", Code: "TUS" });
    result.push({ Id: 13226, Name: "DİŞ HEKİMLERİ İÇİN RESTARAKTİF DİŞ TEDAVİSİ", Code: "TUS" });



    if (id != undefined && id && !isNaN(id) && parseInt(id) > 0 && $.Enumerable.From(result).Any(function (x) { return x.Id == parseInt(id) })) {
        return $.Enumerable.From(result).FirstOrDefault(null, function (x) { return x.Id == parseInt(id) }).Name;
    }
    return result;
}
//ERTELEME_IPTAL_NEDENLERI
function getErtelemeIptalSebepleriTablo2(id) {
    var result = [];
    result.push({ Id: 501, Name: "MEZUN OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 502, Name: "TERK OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 503, Name: "2 YIL ÜST ÜSTE KALDIGINDAN", Code: "10601,10602" });
    result.push({ Id: 504, Name: "YATAY GEÇİŞ", Code: "10601,10602" });
    result.push({ Id: 505, Name: "HEM OKUYUP HEM ASKERE GİTMEK İSTEDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 506, Name: "SAHTE BELGE/İDAREYİ KANDIRMA ", Code: "10601,10602" });
    result.push({ Id: 507, Name: "SEHVEN KAYIT", Code: "10601,10602" });
    result.push({ Id: 508, Name: "VEFAT", Code: "10601,10602" });
    result.push({ Id: 509, Name: "BEDELLİ ASKERLİK", Code: "10601,10602" });
    result.push({ Id: 510, Name: "KAYIT YENİLETMEDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 511, Name: "BAŞKA NEDENLE ERTELEME TALEP EDİLDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 512, Name: "DİĞER", Code: "10601,10602" });
    result.push({ Id: 513, Name: "KANUN HÜKMÜNDE KARARNAME", Code: "10601,10602" });
    result.push({ Id: 901, Name: "MEZUN OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 902, Name: "KAYDI SİLİNDİĞİNDEN / İLİŞİĞİ KESİLDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 903, Name: "ASKERE GİTMEK İSTEDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 904, Name: "BAŞKA NEDENLE ERTELEME TALEP EDİLDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 905, Name: "SAHTE BELGE/İDAREYİ KANDIRMA", Code: "10603,10604,10605" });
    result.push({ Id: 906, Name: "SEHVEN KAYIT", Code: "10603,10604,10605" });
    result.push({ Id: 907, Name: "ASKERLİĞE ELVERİŞLİ DEĞİLDİR RAPORU ALDIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 908, Name: "VEFAT ETTİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 909, Name: "POLİS ADAYI/POLİS MESLEK MEMURU OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 910, Name: "BEDELLİ ASKERLİK", Code: "10603,10604,10605" });
    result.push({ Id: 911, Name: "SÖZLEŞMELİ/MUVAZZAF SUBAY/ASTSUBAY OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 912, Name: "KAYDINI YENİLEMEDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 913, Name: "KAYDINI YENİLETMEDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 914, Name: "KANUN HÜKMÜNDE KARARNAME", Code: "10603,10604,10605" });
    result.push({ Id: 915, Name: "DAHA ÖNCE AYNI SEVİYEDEKİ LİSANSÜSTÜ EĞİTİMDEN MEZUN OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 916, Name: "YATAY GEÇİŞ", Code: "10603,10604,10605" });
    result.push({ Id: 1301, Name: "MEZUN OLDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1302, Name: "İSTİFA ETTİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1303, Name: "ASKERE GİTMEK İSTEDİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1304, Name: "BAŞKA NEDENLE ERTELEME TALEP EDİLDİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1305, Name: "SEHVEN KAYIT", Code: "TUS" });
    result.push({ Id: 1306, Name: "SAHTE BELGE/İDAREYİ KANDIRMA", Code: "TUS" });
    result.push({ Id: 1307, Name: "İLİŞİĞİ KESİLDİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1308, Name: "ASKERLİĞE ELVERİŞLİ DEĞİLDİR RAPORU ALDIĞINDAN", Code: "TUS" });
    result.push({ Id: 1309, Name: "VEFAT ETTİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1310, Name: "BEDELLİ ASKERLİK", Code: "TUS" });
    result.push({ Id: 1311, Name: "NAKLEN AYRILDIĞINDAN", Code: "TUS" });
    result.push({ Id: 1312, Name: "MAHKEME KARARIYLA", Code: "TUS" });
    result.push({ Id: 1313, Name: "KANUN HÜKMÜNDE KARARNAME", Code: "TUS" });



    if (id != undefined && id && !isNaN(id) && parseInt(id) > 0 && $.Enumerable.From(result).Any(function (x) { return x.Id == parseInt(id) })) {
        return $.Enumerable.From(result).FirstOrDefault(null, function (x) { return x.Id == parseInt(id) }).Name;
    }
    return result;
}
//AZAMI_SURE_ASMA_NEDENLERI
function getSureUzatimSebepleriTablo3(id) {
    var result = [];
    result.push({ Id: 1, Name: "KAYIT DURDURMA (LİSANS)", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 2, Name: "OKULDAN UZAKLAŞTIRMA", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 3, Name: "2547/44.MAD.3 DERS BAŞARISIZ", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 4, Name: "2547/44.MAD.4-5 DERS BAŞARISIZ", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 5, Name: "2547/4111 S.K. DEĞİŞİKLİĞİ", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 6, Name: "ÇİFT ANADAL", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 7, Name: "HAZIRLIK SINIFI", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 8, Name: "AF KANUNU", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 9, Name: "KAYDI DONDURMA (YL)", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 10, Name: "OKULDAN UZAKLAŞTIRMA", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 11, Name: "AF KANUNU", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 12, Name: "HAZIRLIK EĞİTİMİ", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 13, Name: "DİL EĞİTİMİ", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 14, Name: "ÖĞRENİM SÜRESİ FARKLILIK GÖSTEREN ÜLKE VE ÜNV.", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 15, Name: "AZAMİ ÖĞRENİM SÜRESİ SONRASI", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 35, Name: "EĞİTİM SÜRESİ İÇİNDE İZİNLİ SAYILMA", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 42, Name: "2547/44.MAD.5 DERS ÜSTÜ BAŞARISIZ", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 55, Name: "AÇIKTA KALMA NEDENİYLE", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 62, Name: "SALGIN HASTALIK", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 75, Name: "TEZ ÇALIŞMALARI", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 95, Name: "2547/GEÇİCİ 67.MADDE", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 96, Name: "SAĞLIK RAPORU", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 115, Name: "YETERLİLİK SINAVI", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 135, Name: "TIPTA UZMANLIK KURULU KARARI GEREĞİ", Code: "10601,10602,10603,10604,10605,TUS" });
    result.push({ Id: 155, Name: "YASAL NEDENLERLE SÜRESİ UZAMIŞTIR", Code: "10601,10602,10603,10604,10605,TUS" });



    if (id != undefined && id && !isNaN(id) && parseInt(id) > 0 && $.Enumerable.From(result).Any(function (x) { return x.Id == parseInt(id) })) {
        return $.Enumerable.From(result).FirstOrDefault(null, function (x) { return x.Id == parseInt(id) }).Name;
    }
    return result;
}
//RED_NEDENLERI
function getRedSebepleriTablo4(id) {
    var result = [];
    result.push({ Id: 501, Name: "OKULA KAYIT TARİHİ BAKAYA KALDIĞI TARİHTEN SONRA OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 502, Name: "OKULA KAYIT TARİHİ YOKLAMA KAÇAĞI OLDUĞU  TARİHTEN SONRA OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 503, Name: "MEVCUT ÖĞRENİM SEVİYESİNDE AZAMİ ÖĞRENİM SÜRESİNİ TAMAMLADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 504, Name: "TALEP EDİLEN ERTELEME  DIŞINDA, BAŞKA NEDENLE HALİ HAZIRDA ERTELİ OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 505, Name: "36. MADDE KAPSAMINDA ERTELEMESİ UYGUN GÖRÜLMEDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 506, Name: "ASKERLİK YÜKÜMLÜLÜĞÜ BULUNMADIĞINDAN (YASADA YAZILI YAŞ SINIRINI TAMAMLADIĞINDAN)", Code: "10601,10602" });
    result.push({ Id: 507, Name: "AYNI VEYA DAHA AŞAĞI SEVİYEDE ÖĞRENİM GÖRDÜĞÜNDEN", Code: "10601,10602" });
    result.push({ Id: 508, Name: "AYNI ÖĞRENİM SEVİYESİNDE BAŞKA BİR ERTELEME TEKLİFİ BULUNDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 510, Name: "YÜKÜMLÜNÜN ASKERLİK İŞLEMİ BAŞLADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 511, Name: "ASKERLİK YÜKÜMLÜLÜĞÜ OLMADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 512, Name: "ASKERLİĞE ELVERİŞLİ DEĞİLDİR KARARI BULUNDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 513, Name: "TALEP EDİLEN ERTELEME SÜRESİ GEÇTİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 514, Name: "YÜKÜMLÜNÜN ASKERLİK İŞLEMİ BAŞLADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 515, Name: "DİKEY GEÇİŞ NEDENİ İLE KAYDI GELEN YÜKÜMLÜNÜN DAHA ÖNCEKİ OKULUNDAN MEZUN KAYDININ OLMAMASI", Code: "10601,10602" });
    result.push({ Id: 516, Name: "İPTAL TEKLİFİNE İLİŞKİN, ÖNCEDEN YAPILMIŞ BİR ÖĞRENCİ ERTELEMESİ BULUNMADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 517, Name: "ERTELEMESİNE İLİŞKİN KANUNİ YAŞ SINIRINI GEÇTİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 518, Name: "TEKLİF EDİLEN ERTELEME SÜRESİNDEN DAHA UZUN SÜRELİ MEVCUT ERTELEMESİ OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 519, Name: "TEKLİF EDİLEN ERTELEME NEDENİ İLE ÖNCESİNDE AYNI ERTELEME NEDENİ İLE ERTELEMESİ YAPILMIŞ VE ERTELEME SÜRESİNİ DOLDURDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 520, Name: "ERTELEME TEKLİF BİLGİLERİNDE EKSİKLİK/UYUMSUZLUK BULUNDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 521, Name: "AYNI NEDENLE TEKLİF EDİLMİŞ VE HENÜZ SONUÇLANMAMIŞ KAYDI OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 522, Name: "SİSTEMDE İŞLENMEMİŞ BİR TEKLİFİ OLDUĞUNDAN,BU TEKLİF SONUÇLANMADAN,YENİ BİR BAŞVURU YAPILAMAZ.", Code: "10601,10602" });
    result.push({ Id: 523, Name: "ERTELEME NEDENİ GİRİLMEMİŞ VEYA HATALI ERTELEME NEDENİ İLE TEKLİF YAPILDIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 524, Name: "İPTAL KAYDI OLMASINA RAĞMEN İPTAL NEDENİ GİRİLMEMİŞ VEYA HATALI İPTAL NEDENİ GÖNDERİLDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 525, Name: "ERTELEMESİNE İLİŞKİN OKUL KODU SİSTEMDE TANIMLI OLMADIĞINDAN REDDEDİLMİŞTİR. TANIMLATMAK İÇİN YÖK İLE İRTİBATA GEÇİLMİŞTİR.", Code: "10601,10602" });
    result.push({ Id: 526, Name: "AZAMİ ÖĞRENİM SÜRESİ HATALI OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 527, Name: "ÖĞRENİM SÜRESİ BOŞ GÖNDERİLDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 528, Name: "BEDELLİ ASKERLİK MÜRACAATI BULUNDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 529, Name: "ERTELEMESİ TEKLİF EDİLEN YÜKÜMLÜNÜN SİSTEMDE KAYDI YOKTUR.", Code: "10601,10602" });
    result.push({ Id: 530, Name: "DİPLOMA SEVİYESİ BOŞ OLARAK GÖNDERİLDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 531, Name: "AZAMİ AŞMA NEDENİNE İLİŞKİN İLAVE SÜRE GİRİLMEDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 532, Name: "OKULUN YURT İÇİ ÖĞRENCİ ERTELEMEYE UYGUN OLMAMASI", Code: "10601,10602" });
    result.push({ Id: 533, Name: "İPTAL TEKLİFİ İÇİN GÖNDERİLMİŞ OKUL BİLGİSİ İLE ÖNCEDEN ERTELEME TEKLİFİNDE BULUNULMUŞ OKUL BİLGİSİ AYNI OLMADIĞINDAN/UYUMSUZ OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 535, Name: "ASKERLİK YOKLAMASINI YAPTIRMADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 536, Name: "DÖRT YILDAN FAZLA SÜRELİ ÖĞRETİM KURUMUNDAN MEZUN OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 537, Name: "YÜKÜMLÜNÜN ASKERLİK SON DURUMUNUN ÖĞRENCİ ERTELEMESİ İÇİN UYGUN OLMADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 538, Name: "İPTAL EDİLECEK ERTELEME KAYDI OLMADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 539, Name: "MEZUN VEYA TERK DURUMUNA AİT İPTAL TEKLİFİNE İLİŞKİN MEZUN/TERK TARİHİ ALANI BOŞ OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 540, Name: "ÖĞRENCİNİN OKUL DURUMU ALANI (OKUYOR/MEZUN/TERK) GÖNDERİLMEDİĞİNDEN", Code: "10601,10602" });
    result.push({ Id: 541, Name: "OKULA KAYIT TARİHİ TANIMLI OLMADIĞINDAN", Code: "10601,10602" });
    result.push({ Id: 542, Name: "KAYIT YENİLEME TARİHİ İTİBARİYLE ERTELEMESİ YAPILAMAZ", Code: "10601,10602" });
    result.push({ Id: 543, Name: "AYNI VEYA DAHA AŞAĞI SEVİYEDE MEZUN KAYDI OLDUĞUNDAN ERTELEME YAPILAMAZ", Code: "10601,10602" });
    result.push({ Id: 544, Name: "AYNI OKUL BİLGİSİ ILE ERTELİ OLDUĞUNDAN", Code: "10601,10602" });
    result.push({ Id: 545, Name: "DİĞER NEDENLERLE", Code: "10601,10602" });
    result.push({ Id: 901, Name: "ASKERLİK YÜKÜMLÜLÜĞÜ BULUNMADIĞINDAN (YASADA YAZILI YAŞ SINIRINI TAMAMLADIĞINDAN)", Code: "10603,10604,10605" });
    result.push({ Id: 902, Name: "ASKERLİK YOKLAMASINI YAPTIRMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 903, Name: "OKULA KAYIT TARİHİ YOKLAMA KAÇAĞI OLDUĞU  TARİHTEN SONRA OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 904, Name: "OKULA KAYIT TARİHİ BAKAYA KALDIĞI TARİHTEN SONRA OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 905, Name: "BAKAYA KALMAK SUÇUNDAN MAHKEMESİ DEVAM ETTİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 906, Name: "YOKLAMA KAÇAĞI VE/VEYA BAKAYA KALMAK SUÇUNDAN CEZA ALDIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 908, Name: "YÜKÜMLÜNÜN ASKERLİK İŞLEMİ BAŞLADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 909, Name: "KURUM, 217 SAYILI K.H.K. KAPSAMINA GİREN KAMU KURUMLARI ARASINDA OLMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 910, Name: "TALEP EDİLEN ERTELEME  DIŞINDA, BAŞKA NEDENLE HALİ HAZIRDA ERTELİ OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 911, Name: "ASKERLİĞE ELVERİŞLİ DEĞİLDİR KARARI BULUNDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 912, Name: "MEVCUT ÖĞRENİM SEVİYESİNDE AZAMİ ÖĞRENİM SÜRESİNİ TAMAMLADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 913, Name: "LİSANSÜSTÜ EĞİTİM ÖĞRETİM YÖNETMELİĞİNDE BELİRTİLEN SÜREYİ AŞTIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 914, Name: "DÖRT YILDAN FAZLA SÜRELİ ÖĞRETİM KURUMUNDAN MEZUN OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 915, Name: "FİİLEN EĞİTİME BAŞLAMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 916, Name: "AYNI DÜZEYDE LİSANSÜSTÜ EĞİTİMDEN MEZUN OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 917, Name: "YETKİLİ KURUM TEKLİF YAPMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 919, Name: "BAKAYA KALMAK SUÇUNDAN CEZA ALDIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 920, Name: "ASKERLİK YÜKÜMLÜLÜĞÜ OLMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 921, Name: "TALEP EDİLEN ERTELEME SÜRESİ GEÇTİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 923, Name: "İSTENİLEN TARİHE KADAR ASKERE SEVK EDİLMEYECEĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 924, Name: "TEKLİF YAZISI İMZASIZ GELDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 925, Name: "YETKİLİ KURUM AMİRİ İMZALAMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 926, Name: "YÖNETMELİĞE UYGUN TEKLİF YAPILMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 927, Name: "ERTELEMESİNİN YAPILMASINA YASAL İMKAN OLMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 928, Name: "BU KONUDA DAHA ÖNCE GÖNDERİLEN TEKLİFİNİZE TIPKIÇEKİMİ EK'TE GÖNDERİLEN YAZIMIZ İLE CEVAP VERİLMİŞTİR.", Code: "10603,10604,10605" });
    result.push({ Id: 929, Name: "YOKLAMA KAÇAĞI SUÇUNDAN MAHKEMESİ DEVAM ETTİĞİNDEN.", Code: "10603,10604,10605" });
    result.push({ Id: 930, Name: "MUHTELİF YAZIŞMA", Code: "10603,10604,10605" });
    result.push({ Id: 931, Name: "ERTELEME TEKLİF BİLGİLERİNDE EKSİKLİK/UYUMSUZLUK BULUNDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 932, Name: "TEKLİF FORMU MÜHÜRSÜZ GÖNDERİLDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 933, Name: "YOKLAMA KAÇAĞI KALMAK SUÇUNDAN CEZA ALDIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 934, Name: "AYNI ÖĞRENİM SEVİYESİNDE MEZUNİYET BİLGİSİ BULUNDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 935, Name: "AF KANUNU KAPSAMINDA ÖĞRENCİLİK SAFAHATI AÇIKLANMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 936, Name: "MSB SEVK TEHİRİ İŞLEMLERİ YÖNETMELİĞİ'NİN 7.MADDE 16.FIKRASI GEREĞİ, TEKLİF FORMU KAŞE İMZALI OLARAK GÖNDERİLDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 937, Name: "POLİS MESLEK MEMURU/POLİS ADAYI OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 938, Name: "BEDELLİ ASKERLİK MÜRACAATI BULUNDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 939, Name: "YÜKÜMLÜNÜN ASKERLİK İŞLEMİ BAŞLADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 940, Name: "KİMLİK BİLGİLERİNDE YANLIŞLIK OLDUĞU TESBİT EDİLDİĞİNDEN.", Code: "10603,10604,10605" });
    result.push({ Id: 941, Name: "BAŞKA BİR ÜNİVERSİTEDE LİSANSÜSTÜ EĞİTİME KAYITLI OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 942, Name: "BAKAYA KALMAK SUÇUNDAN KESİNLEŞMİŞ İDARİ PARA CEZASI OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 943, Name: "OKULA KAYIT TARİHİ BAKAYA KALDIĞI TARİHTEN SONRA OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 944, Name: "FARKLI BİR BÖLÜMDE LİSANSÜSTÜ EĞİTİME KAYITLI OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 945, Name: "TEKLİF FORMU E-İMZA İLE İMZALANMIŞ, EVRAK DOĞRULAMA ADRESİ TEKLİF FORMUNDA BELİRTİLMEMİŞ", Code: "10603,10604,10605" });
    result.push({ Id: 946, Name: "AYNI NEDENLE TEKLİF EDİLMİŞ, SONUÇLANMAMIŞ KAYDINIZ OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 947, Name: "SİSTEMDE İŞLENMEMİŞ BİR TEKLİFİ OLDUĞUNDAN,BU TEKLİF SONUÇLANMADAN,YENİ BİR BAŞVURU YAPILAMAZ.", Code: "10603,10604,10605" });
    result.push({ Id: 948, Name: "ERTELEME NEDENİ GİRİLMEMİŞ VEYA HATALI ERTELEME NEDENİ İLE TEKLİF YAPILDIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 949, Name: "İPTAL KAYDI OLMASINA RAĞMEN İPTAL NEDENİ GİRİLMEMİŞ VEYA HATALI İPTAL NEDENİ GÖNDERİLDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 950, Name: "AZAMİ AŞMA NEDENİ HATALI GÖNDERİLDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 951, Name: "ÖĞRENİM SÜRESİ BOŞ GÖNDERİLDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 952, Name: "ERTELEMESİNE İLİŞKİN OKUL KODU SİSTEMDE TANIMLI OLMADIĞINDAN REDDEDİLMİŞTİR. TANIMLATMAK İÇİN YÖK İLE İRTİBATA GEÇİLMİŞTİR.", Code: "10603,10604,10605" });
    result.push({ Id: 953, Name: "ERTELEMESİ TEKLİF EDİLEN YÜKÜMLÜNÜN SİSTEMDE KAYDI YOKTUR.", Code: "10603,10604,10605" });
    result.push({ Id: 954, Name: "AZAMİ AŞMA NEDENİNE İLİŞKİN İLAVE SÜRE GİRİLMEDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 955, Name: "ERTELEME TEKLİF BİLGİLERİNDE EKSİKLİK/UYUMSUZLUK BULUNDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 956, Name: "GÖNDERİLEN OKUL BİLGİSİ LİSANS ÜSTÜ SEVİYESİNDE BİR OKUA AİT DEĞİLDİR", Code: "10603,10604,10605" });
    result.push({ Id: 957, Name: "İPTAL TEKLİFİ İÇİN GÖNDERİLMİŞ OKUL BİLGİSİ İLE ÖNCEDEN ERTELEME TEKLİFİNDE BULUNULMUŞ OKUL BİLGİSİ AYNI OLMADIĞINDAN/UYUMSUZ OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 958, Name: "TUS ERTELEME NEDENİ OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 960, Name: "İPTAL EDİLECEK ERTELEME KAYDI OLMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 961, Name: "ÖĞRENCİNİN OKUL DURUMU ALANI (OKUYOR/MEZUN/TERK) GÖNDERİLMEDİĞİNDEN", Code: "10603,10604,10605" });
    result.push({ Id: 962, Name: "OKULA KAYIT TARİHİ TANIMLI OLMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 963, Name: "MEZUN VEYA TERK DURUMUNA AİT İPTAL TEKLİFİNE İLİŞKİN MEZUN/TERK TARİHİ ALANI BOŞ OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 964, Name: "TEKLİF EDİLEN ERTELEME SÜRESİNDEN DAHA UZUN SÜRELİ MEVCUT ERTELEMESİ OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 965, Name: "İPTAL TEKLİFİNE İLİŞKİN, ÖNCEDEN BİR YÜKSEK LİSAN ÖĞRENCİ ERTELEMESİ OLMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 966, Name: "DAHA ONCEDEN HERHANGİ BİR YÜKSEK LİSANS ERTELEMESİ BULUNMADIĞINDAN", Code: "10603,10604,10605" });
    result.push({ Id: 967, Name: "AYNI OKUL BİLGİSİ ILE ERTELİ OLDUĞUNDAN", Code: "10603,10604,10605" });
    result.push({ Id: 968, Name: "DİĞER NEDENLERLE", Code: "10603,10604,10605" });
    result.push({ Id: 1301, Name: "YASADA YAZILI YAŞ SINIRINI TAMAMLADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1302, Name: "ERTELEME İÇİN GEREKLİ, DAHA ÖNCE YAPILMIŞ YOKLAMASI BULUNMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1303, Name: "ERTELEMESİ BAŞLADIĞINDA YOKLAMA KAÇAĞI OLDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1304, Name: "BAKAYA KALMAK SUÇUNDAN ARANDIĞINDAN", Code: "TUS" });
    result.push({ Id: 1305, Name: "BAKAYA KALMAK SUÇUNDAN MAHKEMESİ DEVAM ETTİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1308, Name: "YÜKÜMLÜNÜN ASKERLİK İŞLEMİ BAŞLADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1309, Name: "KURUM 217 SAYILI K.H.K. KAPSAMINA GİREN KAMU KURUMLARI ARASINDA OLMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1310, Name: "BAŞKA BİR NEDENLE ERTELİ OLDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1311, Name: "ASKERLİĞE ELVERİŞLİ DEĞİLDİR KARARI BULUNDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1312, Name: "AZAMİ SÜRESİNİ TAMAMLADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1313, Name: "TUS KAZANANLAR LİSTESİNDE İSMİ OLMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1314, Name: "TAMAMLADIĞI UZMANLIK DALININ HARİCİNDE YAN DAL İHTİSAS YAPTIĞINDAN", Code: "TUS" });
    result.push({ Id: 1315, Name: "YOKLAMASINI YAPTIRMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1316, Name: "YOKLAMA KAÇAĞI KALMAK SUÇUNDAN CEZA ALDIĞINDAN", Code: "TUS" });
    result.push({ Id: 1317, Name: "ASKERLİK YÜKÜMLÜLÜĞÜ OLMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1318, Name: "İSTENİLEN ERTELEME SÜRESİ GEÇTİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1319, Name: "AYNI DÜZEYDE LİSANSÜSTÜ EĞİTİMDEN MEZUN OLDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1320, Name: "KİMLİK BİLGİLERİ UYUŞMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1321, Name: "KAYNAKDA BULUNMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1322, Name: "İSTENİLEN TARİHE KADAR SEVKE TABÎ TUTULMAYACAĞINDAN", Code: "TUS" });
    result.push({ Id: 1323, Name: "TEKLİF YAZISI İMZASIZ GELDİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1324, Name: "FİİLEN EĞİTİME BAŞLAMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1325, Name: "YETKİLİ KURUM AMİRİ İMZALAMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1326, Name: "YETKİLİ KURUM TEKLİF YAPMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1327, Name: "YÖNETMELİĞE UYGUN TEKLİF YAPILMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1328, Name: "ERTELEMESİNİN YAPILMASINA YASAL İMKAN OLMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1329, Name: "BU KONUDA DAHA ÖNCE GÖNDERİLEN TEKLİFİNİZE TIPKIÇEKİMİ EK'TE GÖNDERİLEN YAZIMIZ İLE CEVAP VERİLMİŞTİR.", Code: "TUS" });
    result.push({ Id: 1330, Name: "YOKLAMA KAÇAĞI SUÇUNDAN MAHKEMESİ DEVAM ETTİĞİNDEN.", Code: "TUS" });
    result.push({ Id: 1331, Name: "MUHTELİF YAZIŞMA", Code: "TUS" });
    result.push({ Id: 1332, Name: "TEKLİF FORMU EKSİK DOLDURULDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1333, Name: "TEKLİF FORMU MÜHÜRSÜZ GÖNDERİLDİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1334, Name: "BAKAYA KALMAK SUÇUNDAN CEZA ALDIĞINDAN", Code: "TUS" });
    result.push({ Id: 1335, Name: "MSB SEVK TEHİRİ İŞLEMLERİ YÖNETMELİĞİ'NİN 7.MADDE 16.FIKRASI GEREĞİ, TEKLİF FORMU KAŞE İMZALI OLARAK GÖNDERİLDİĞİNDEN", Code: "TUS" });
    result.push({ Id: 1336, Name: "BEDELLİ ASKERLİK MÜRACAATI BULUNDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1337, Name: "KİMLİK BİLGİLERİNDE YANLIŞLIK OLDUĞU TESBİT EDİLDİĞİNDEN.", Code: "TUS" });
    result.push({ Id: 1338, Name: "HİZMET ŞEKLİ UYGUN OLMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1339, Name: "BAKAYA KALMAK SUÇUNDAN KESİNLEŞMİŞ İDARİ PARA CEZASI OLDUĞUNDAN", Code: "TUS" });
    result.push({ Id: 1340, Name: "TEKLİF FORMU E-İMZA İLE İMZALANMIŞ, EVRAK DOĞRULAMA ADRESİ TEKLİF FORMUNDA BELİRTİLMEMİŞ", Code: "TUS" });
    result.push({ Id: 1341, Name: "MEZUNİYET/TERK TARİHİ TANIMLI OLMADIĞINDAN", Code: "TUS" });
    result.push({ Id: 1342, Name: "ERTELEMESİ TEKLİF EDİLEN YÜKÜMLÜNÜN SİSTEMDE KAYDI YOKTUR.", Code: "TUS" });
    result.push({ Id: 2019, Name: "İPTAL KAYDI OLMASINA RAĞMEN İPTAL NEDENİ GİRİLMEMİŞ VEYA HATALI İPTAL NEDENİ GÖNDERİLDİĞİNDEN", Code: "10601,10602" });



    if (id != undefined && id && !isNaN(id) && parseInt(id) > 0 && $.Enumerable.From(result).Any(function (x) { return x.Id == parseInt(id) })) {
        return $.Enumerable.From(result).FirstOrDefault(null, function (x) { return x.Id == parseInt(id) }).Name;
    }
    return result;
}
//************************************************************************
//***************************  Yöksis Asal Enumları **********************
//************************************************************************




var _dataTableLang = {
    "sDecimal": ",",
    "sEmptyTable": "Tabloda herhangi bir veri mevcut deðil",
    "sInfo": "_TOTAL_ kayıttan _START_ - _END_ arasındaki kayıtlar gösteriliyor",
    "sInfoEmpty": "Kayıt yok",
    "sInfoFiltered": "(_MAX_ kayıt içerisinden bulunan)",
    "sInfoPostFix": "",
    "sInfoThousands": ".",
    "sLengthMenu": "Sayfada _MENU_ kayıt göster",
    "sLoadingRecords": "Yükleniyor...",
    "sProcessing": "ışleniyor...",
    "sSearch": "Ara:",
    "sZeroRecords": "Eşleşen kayıt bulunamadı",
    "oPaginate": {
        "sFirst": "ilk",
        "sLast": "Son",
        "sNext": "Sonraki",
        "sPrevious": "Önceki"
    },
    "oAria": {
        "sSortAscending": ": artan sütun sıralamasını aktifleştir",
        "sSortDescending": ": azalan sütun sıralamasını aktifleştir"
    }
};
