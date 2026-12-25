'use strict';
'require baseclass';
'require fs';

return baseclass.extend({
	title: '硬件状态',

	load: function() {
		return fs.exec('/usr/bin/hg5585f-status').then(function(res) {
			return (res && res.stdout) ? res.stdout.trim() : '';
		}).catch(function() {
			return '';
		});
	},

	render: function(output) {
		var info = {};

		(output || '').split(/\r?\n/).forEach(function(line) {
			var p = line.indexOf('=');
			if (p > 0)
				info[line.substring(0, p)] = line.substring(p + 1);
		});

		function temp(v) {
			return v ? v + ' °C' : '-';
		}

		var fields = [
			'CPU 温度', temp(info.cpu_temp)
		];

		if (info.cpu_die_temp)
			fields.push('CPU Die 温度', temp(info.cpu_die_temp));
		if (info.wifi_temp)
			fields.push('WiFi 温度', temp(info.wifi_temp));

		fields.push('NPU 状态', info.npu_state || '未知');
		if (info.npu_fw)
			fields.push('NPU 固件', info.npu_fw);
		if (info.npu_cores)
			fields.push('NPU 核心数', info.npu_cores);
		fields.push('NPU 挂载', info.npu_attached || '未知');

		var table = E('table', { 'class': 'table' });

		for (var i = 0; i < fields.length; i += 2) {
			table.appendChild(E('tr', { 'class': 'tr' }, [
				E('td', { 'class': 'td left', 'width': '33%' }, [ fields[i] ]),
				E('td', { 'class': 'td left' }, [ fields[i + 1] != null ? fields[i + 1] : '-' ])
			]));
		}

		return table;
	}
});
