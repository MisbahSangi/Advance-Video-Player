import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

enum CastDeviceType {
  dlna,
  chromecast,
  airplay,
  unknown,
}

enum CastState {
  idle,
  discovering,
  connecting,
  connected,
  playing,
  paused,
  buffering,
  error,
}

class CastDevice {
  final String id;
  final String name;
  final String host;
  final int port;
  final CastDeviceType type;
  final String? modelName;
  final String? manufacturer;
  final String? controlUrl;
  final Map<String, dynamic> metadata;

  CastDevice({
    required this.id,
    required this.name,
    required this.host,
    required this.port,
    required this.type,
    this.modelName,
    this.manufacturer,
    this.controlUrl,
    this.metadata = const {},
  });

  IconData get icon {
    switch (type) {
      case CastDeviceType.dlna:
        return Icons.tv;
      case CastDeviceType.chromecast:
        return Icons.cast;
      case CastDeviceType.airplay:
        return Icons.airplay;
      case CastDeviceType.unknown:
        return Icons.devices;
    }
  }

  String get typeLabel {
    switch (type) {
      case CastDeviceType.dlna:
        return 'DLNA';
      case CastDeviceType.chromecast:
        return 'Chromecast';
      case CastDeviceType.airplay:
        return 'AirPlay';
      case CastDeviceType.unknown:
        return 'Unknown';
    }
  }
}

class CastProvider extends ChangeNotifier {
  final List<CastDevice> _devices = [];
  CastDevice? _connectedDevice;
  CastState _state = CastState.idle;
  String? _errorMessage;

  // Current media info
  String? _currentMediaUrl;
  String? _currentMediaTitle;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  Timer? _discoveryTimer;
  Timer? _positionTimer;

  // Getters
  List<CastDevice> get devices => _devices;
  CastDevice? get connectedDevice => _connectedDevice;
  CastState get state => _state;
  String? get errorMessage => _errorMessage;
  bool get isConnected => _connectedDevice != null;
  bool get isPlaying => _state == CastState.playing;
  String? get currentMediaUrl => _currentMediaUrl;
  String? get currentMediaTitle => _currentMediaTitle;
  Duration get position => _position;
  Duration get duration => _duration;

  CastProvider() {
    // On mobile, defer network discovery to reduce startup jank
    if (Platform.isAndroid || Platform.isIOS) {
      Future.delayed(const Duration(seconds: 2), () => startDiscovery());
    } else {
      // Desktop: discover immediately (fast enough)
      startDiscovery();
    }
  }

  Future<void> startDiscovery() async {
    if (_state == CastState.discovering) return;

    _state = CastState.discovering;
    _devices.clear();
    _errorMessage = null;
    notifyListeners();

    try {
      // Discover DLNA devices
      await _discoverDLNA();

      // Additional discovery methods can be added here
      // await _discoverChromecast();
      // await _discoverAirPlay();
    } catch (e) {
      debugPrint('Discovery error: $e');
      _errorMessage = 'Discovery failed:  $e';
    }

    _state = CastState.idle;
    notifyListeners();
  }

  Future<void> _discoverDLNA() async {
    const ssdpAddress = '239.255.255.250';
    const ssdpPort = 1900;

    const searchRequest = 'M-SEARCH * HTTP/1.1\r\n'
        'HOST:  239.255.255.250:1900\r\n'
        'MAN: "ssdp:discover"\r\n'
        'MX: 3\r\n'
        'ST: urn:schemas-upnp-org:device:MediaRenderer:1\r\n'
        '\r\n';

    try {
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);

      socket.broadcastEnabled = true;
      socket.send(
        utf8.encode(searchRequest),
        InternetAddress(ssdpAddress),
        ssdpPort,
      );

      final completer = Completer<void>();
      final discoveredLocations = <String>{};

      socket.listen((event) async {
        if (event == RawSocketEvent.read) {
          final datagram = socket.receive();
          if (datagram != null) {
            final response = utf8.decode(datagram.data);

            // Parse LOCATION header
            final locationMatch =
                RegExp(r'LOCATION:\s*(.+)', caseSensitive: false)
                    .firstMatch(response);

            if (locationMatch != null) {
              final location = locationMatch.group(1)?.trim();
              if (location != null && !discoveredLocations.contains(location)) {
                discoveredLocations.add(location);
                await _fetchDLNADeviceInfo(location);
              }
            }
          }
        }
      });

      // Wait for responses
      await Future.delayed(const Duration(seconds: 4));
      socket.close();

      if (!completer.isCompleted) {
        completer.complete();
      }
    } catch (e) {
      debugPrint('DLNA discovery error: $e');
    }
  }

  Future<void> _fetchDLNADeviceInfo(String location) async {
    try {
      final response = await http.get(Uri.parse(location)).timeout(
            const Duration(seconds: 5),
          );

      if (response.statusCode == 200) {
        final document = XmlDocument.parse(response.body);
        final root = document.rootElement;

        // Find device element
        final deviceElement = root.findAllElements('device').firstOrNull;
        if (deviceElement == null) return;

        final friendlyName =
            deviceElement.findElements('friendlyName').firstOrNull?.innerText ??
                'Unknown Device';
        final modelName =
            deviceElement.findElements('modelName').firstOrNull?.innerText;
        final manufacturer =
            deviceElement.findElements('manufacturer').firstOrNull?.innerText;
        final udn = deviceElement.findElements('UDN').firstOrNull?.innerText ??
            location;

        // Find AVTransport control URL
        String? controlUrl;
        final serviceList =
            deviceElement.findElements('serviceList').firstOrNull;
        if (serviceList != null) {
          for (final service in serviceList.findElements('service')) {
            final serviceType =
                service.findElements('serviceType').firstOrNull?.innerText;
            if (serviceType?.contains('AVTransport') == true) {
              controlUrl =
                  service.findElements('controlURL').firstOrNull?.innerText;
              break;
            }
          }
        }

        // Parse host from location
        final uri = Uri.parse(location);

        final device = CastDevice(
          id: udn,
          name: friendlyName,
          host: uri.host,
          port: uri.port,
          type: CastDeviceType.dlna,
          modelName: modelName,
          manufacturer: manufacturer,
          controlUrl: controlUrl,
          metadata: {
            'location': location,
          },
        );

        // Avoid duplicates
        if (!_devices.any((d) => d.id == device.id)) {
          _devices.add(device);
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Error fetching DLNA device info:  $e');
    }
  }

  Future<bool> connect(CastDevice device) async {
    try {
      _state = CastState.connecting;
      _errorMessage = null;
      notifyListeners();

      // Test connection by querying device
      if (device.type == CastDeviceType.dlna) {
        final success = await _testDLNAConnection(device);
        if (success) {
          _connectedDevice = device;
          _state = CastState.connected;
          notifyListeners();
          return true;
        }
      }

      _state = CastState.error;
      _errorMessage = 'Failed to connect to device';
      notifyListeners();
      return false;
    } catch (e) {
      _state = CastState.error;
      _errorMessage = 'Connection error: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> _testDLNAConnection(CastDevice device) async {
    try {
      final location = device.metadata['location'] as String?;
      if (location == null) return false;

      final response = await http.get(Uri.parse(location)).timeout(
            const Duration(seconds: 5),
          );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  void disconnect() {
    _stopPositionTracking();
    _connectedDevice = null;
    _state = CastState.idle;
    _currentMediaUrl = null;
    _currentMediaTitle = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    notifyListeners();
  }

  Future<bool> castMedia(String url, {String? title, String? mimeType}) async {
    if (_connectedDevice == null) return false;

    try {
      _state = CastState.buffering;
      _currentMediaUrl = url;
      _currentMediaTitle = title ?? url.split('/').last;
      notifyListeners();

      if (_connectedDevice!.type == CastDeviceType.dlna) {
        final success =
            await _castToDLNA(url, title: title, mimeType: mimeType);
        if (success) {
          _state = CastState.playing;
          _startPositionTracking();
          notifyListeners();
          return true;
        }
      }

      _state = CastState.error;
      _errorMessage = 'Failed to cast media';
      notifyListeners();
      return false;
    } catch (e) {
      _state = CastState.error;
      _errorMessage = 'Cast error: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> _castToDLNA(String url,
      {String? title, String? mimeType}) async {
    if (_connectedDevice == null) return false;

    final device = _connectedDevice!;
    final controlUrl = device.controlUrl;
    if (controlUrl == null) return false;

    final baseUrl = 'http://${device.host}:${device.port}';
    final fullControlUrl =
        controlUrl.startsWith('http') ? controlUrl : '$baseUrl$controlUrl';

    // SetAVTransportURI SOAP action
    final soapBody = '''<? xml version="1.0" encoding="utf-8"?>
<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">
  <s:Body>
    <u:SetAVTransportURI xmlns: u="urn:schemas-upnp-org: service:AVTransport: 1">
      <InstanceID>0</InstanceID>
      <CurrentURI>$url</CurrentURI>
      <CurrentURIMetaData></CurrentURIMetaData>
    </u:SetAVTransportURI>
  </s: Body>
</s:Envelope>''';

    try {
      final response = await http
          .post(
            Uri.parse(fullControlUrl),
            headers: {
              'Content-Type': 'text/xml; charset="utf-8"',
              'SOAPAction':
                  '"urn:schemas-upnp-org: service:AVTransport:1#SetAVTransportURI"',
            },
            body: soapBody,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // Send Play command
        return await _sendDLNACommand('Play');
      }
      return false;
    } catch (e) {
      debugPrint('DLNA cast error: $e');
      return false;
    }
  }

  Future<bool> _sendDLNACommand(String command) async {
    if (_connectedDevice == null) return false;

    final device = _connectedDevice!;
    final controlUrl = device.controlUrl;
    if (controlUrl == null) return false;

    final baseUrl = 'http://${device.host}:${device.port}';
    final fullControlUrl =
        controlUrl.startsWith('http') ? controlUrl : '$baseUrl$controlUrl';

    final soapBody = '''<? xml version="1.0" encoding="utf-8"?>
<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s: encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">
  <s:Body>
    <u: $command xmlns:u="urn:schemas-upnp-org:service:AVTransport:1">
      <InstanceID>0</InstanceID>
      <Speed>1</Speed>
    </u:$command>
  </s:Body>
</s:Envelope>''';

    try {
      final response = await http
          .post(
            Uri.parse(fullControlUrl),
            headers: {
              'Content-Type': 'text/xml; charset="utf-8"',
              'SOAPAction':
                  '"urn:schemas-upnp-org: service:AVTransport:1#$command"',
            },
            body: soapBody,
          )
          .timeout(const Duration(seconds: 5));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('DLNA command error: $e');
      return false;
    }
  }

  Future<void> play() async {
    if (_connectedDevice?.type == CastDeviceType.dlna) {
      final success = await _sendDLNACommand('Play');
      if (success) {
        _state = CastState.playing;
        notifyListeners();
      }
    }
  }

  Future<void> pause() async {
    if (_connectedDevice?.type == CastDeviceType.dlna) {
      final success = await _sendDLNACommand('Pause');
      if (success) {
        _state = CastState.paused;
        notifyListeners();
      }
    }
  }

  Future<void> stop() async {
    if (_connectedDevice?.type == CastDeviceType.dlna) {
      await _sendDLNACommand('Stop');
    }
    _stopPositionTracking();
    _state = CastState.connected;
    _currentMediaUrl = null;
    _currentMediaTitle = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    notifyListeners();
  }

  Future<void> seek(Duration position) async {
    if (_connectedDevice == null) return;

    if (_connectedDevice!.type == CastDeviceType.dlna) {
      final device = _connectedDevice!;
      final controlUrl = device.controlUrl;
      if (controlUrl == null) return;

      final baseUrl = 'http://${device.host}: ${device.port}';
      final fullControlUrl =
          controlUrl.startsWith('http') ? controlUrl : '$baseUrl$controlUrl';

      final timeString = _formatDurationForDLNA(position);

      final soapBody = '''<?xml version="1.0" encoding="utf-8"?>
<s:Envelope xmlns: s="http://schemas.xmlsoap. org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap. org/soap/encoding/">
  <s:Body>
    <u: Seek xmlns:u="urn:schemas-upnp-org:service:AVTransport:1">
      <InstanceID>0</InstanceID>
      <Unit>REL_TIME</Unit>
      <Target>$timeString</Target>
    </u:Seek>
  </s:Body>
</s:Envelope>''';

      try {
        await http.post(
          Uri.parse(fullControlUrl),
          headers: {
            'Content-Type': 'text/xml; charset="utf-8"',
            'SOAPAction': '"urn: schemas-upnp-org:service: AVTransport:1#Seek"',
          },
          body: soapBody,
        );
        _position = position;
        notifyListeners();
      } catch (e) {
        debugPrint('DLNA seek error:  $e');
      }
    }
  }

  String _formatDurationForDLNA(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes: $seconds';
  }

  void _startPositionTracking() {
    _positionTimer?.cancel();
    _positionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updatePosition();
    });
  }

  void _stopPositionTracking() {
    _positionTimer?.cancel();
    _positionTimer = null;
  }

  Future<void> _updatePosition() async {
    if (_connectedDevice == null || _state != CastState.playing) return;

    // Query position from device
    // This would require GetPositionInfo SOAP call
    // For simplicity, we increment locally
    _position += const Duration(seconds: 1);
    notifyListeners();
  }

  @override
  void dispose() {
    _discoveryTimer?.cancel();
    _positionTimer?.cancel();
    super.dispose();
  }
}
