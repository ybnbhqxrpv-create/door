import Foundation
import CoreBluetooth
import Combine

struct LockDevice: Identifiable {
    let id:String; let name:String; let rssi:Int; let peripheral:CBPeripheral
}

final class BLEManager:NSObject,ObservableObject,CBCentralManagerDelegate,CBPeripheralDelegate {
    @Published var devices:[LockDevice]=[]
    @Published var connected=false
    @Published var notificationsOn=false
    @Published var status="Готов к поиску."
    @Published var gattReport=""
    @Published var fff3Value=""
    @Published var advertisement="Пока нет данных BLE-рекламы."
    @Published var logs:[String]=[]
    private var central:CBCentralManager!
    private var active:CBPeripheral?
    private var fff1:CBCharacteristic?
    private var fff2:CBCharacteristic?
    private var fff3:CBCharacteristic?
    private var newProtocolFlag:UInt16?
    private var sessionSent=false
    private let serviceID=CBUUID(string:"FFF0")
    private let fff1ID=CBUUID(string:"FFF1")
    private let fff2ID=CBUUID(string:"FFF2")
    private let fff3ID=CBUUID(string:"FFF3")

    override init() { super.init(); central=CBCentralManager(delegate:self,queue:nil) }
    func log(_ s:String) { let t=DateFormatter.localizedString(from:Date(),dateStyle:.none,timeStyle:.medium); DispatchQueue.main.async { self.logs.insert("[\(t)] \(s)",at:0); if self.logs.count>500 { self.logs.removeLast() } } }
    func clearLog(){logs=[]}
    func startScan(){
        guard central.state == .poweredOn else { status="Включи Bluetooth и повтори поиск."; log(status); return }
        devices=[]; status="Ищем HSJ-LOCK / LeZn D14…"; log("Начало BLE-сканирования.")
        central.scanForPeripherals(withServices:nil,options:[CBCentralManagerScanOptionAllowDuplicatesKey:false])
        DispatchQueue.main.asyncAfter(deadline:.now()+12){ [weak self] in self?.central.stopScan(); if self?.status == "Ищем HSJ-LOCK / LeZn D14…" { self?.status="Сканирование завершено." } }
    }
    func centralManagerDidUpdateState(_ central:CBCentralManager){
        let s:String
        switch central.state { case .poweredOn:s="Bluetooth готов."; case .poweredOff:s="Bluetooth выключен."; case .unauthorized:s="Нет разрешения Bluetooth."; case .unsupported:s="BLE не поддерживается."; case .resetting:s="Bluetooth перезапускается."; default:s="Bluetooth недоступен." }
        status=s; log(s)
    }
    func centralManager(_ central:CBCentralManager,didDiscover p:CBPeripheral,advertisementData:[String:Any],rssi RSSI:NSNumber){
        let name=(advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? p.name ?? "BLE device"
        let target=name.uppercased().contains("HSJ") || name.uppercased().contains("LOCK") || name.uppercased().contains("LEZN") || p.identifier.uuidString.lowercased().contains("60d87f0001d3")
        guard target else { return }
        if !devices.contains(where:{$0.id==p.identifier.uuidString}) { devices.append(LockDevice(id:p.identifier.uuidString,name:name,rssi:RSSI.intValue,peripheral:p)); log("Найдено: \(name), RSSI \(RSSI) dBm") }
        var lines=["Устройство: \(name)","UUID: \(p.identifier.uuidString)","RSSI: \(RSSI) dBm"]
        if let m=advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data { lines.append("Manufacturer: "+m.map{String(format:"%02X",$0)}.joined(separator:" ")) }
        if let sd=advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID:Data] { for (k,v) in sd { lines.append("Service data \(k): "+v.map{String(format:"%02X",$0)}.joined(separator:" ")) } }
        advertisement=lines.joined(separator:"\n")
        if let m=advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data, m.count>0 { newProtocolFlag=UInt16(m.last!) }
    }
    func connect(_ d:LockDevice){ central.stopScan(); active=d.peripheral; active?.delegate=self; status="Подключаемся к \(d.name)…"; log(status); central.connect(d.peripheral,options:nil) }
    func centralManager(_ central:CBCentralManager,didConnect p:CBPeripheral){ connected=true; status="BLE подключён. Ищем GATT-сервисы…"; log(status); p.discoverServices(nil) }
    func centralManager(_ central:CBCentralManager,didFailToConnect p:CBPeripheral,error:Error?){ connected=false; status="Ошибка подключения: \(error?.localizedDescription ?? "неизвестно")"; log(status) }
    func centralManager(_ central:CBCentralManager,didDisconnectPeripheral p:CBPeripheral,error:Error?){ connected=false; notificationsOn=false; status="BLE отключён."; log(status) }
    func peripheral(_ p:CBPeripheral,didDiscoverServices error:Error?){
        if let error=error { log("Ошибка GATT services: \(error)"); return }
        let services=p.services ?? []; var rows=["Найдено сервисов: \(services.count)"]
        for s in services { rows.append("Сервис: \(s.uuid)") ; p.discoverCharacteristics(nil,for:s) }
        gattReport=rows.joined(separator:"\n"); log(gattReport)
    }
    func peripheral(_ p:CBPeripheral,didDiscoverCharacteristicsFor service:CBService,error:Error?){
        if let e=error { log("Ошибка характеристик: \(e)"); return }
        for c in service.characteristics ?? [] {
            var flags:[String]=[]
            if c.properties.contains(.read) { flags.append("READ") }
            if c.properties.contains(.write) { flags.append("WRITE") }
            if c.properties.contains(.writeWithoutResponse) { flags.append("WRITE_NO_RESPONSE") }
            if c.properties.contains(.notify) { flags.append("NOTIFY") }
            if c.properties.contains(.indicate) { flags.append("INDICATE") }
            gattReport += "\n  \(c.uuid) [\(flags)]"
            if service.uuid==serviceID {
                if c.uuid==fff1ID { fff1=c }
                if c.uuid==fff2ID { fff2=c; if c.properties.contains(.notify) || c.properties.contains(.indicate) { p.setNotifyValue(true,for:c) } }
                if c.uuid==fff3ID { fff3=c }
            }
        }
    }
    func peripheral(_ p:CBPeripheral,didUpdateNotificationStateFor c:CBCharacteristic,error:Error?){
        if let e=error { log("FFF2 подписка: ошибка \(e)"); return }
        notificationsOn=c.isNotifying; status=notificationsOn ? "Подписка FFF2 включена. Ждём данные." : "FFF2 уведомления не включены."
        log(status)
    }
    func peripheral(_ p:CBPeripheral,didUpdateValueFor c:CBCharacteristic,error:Error?){
        if let e=error { log("Чтение/уведомление \(c.uuid): \(e)"); return }
        let data=c.value ?? Data(); let hex=data.map{String(format:"%02X",$0)}.joined(separator:" ")
        if c.uuid==fff3ID { fff3Value=hex; log("FFF3 READ: \(hex)") }
        else if c.uuid==fff2ID { log("FFF2 NOTIFY: \(hex)") }
    }
    func readFFF3(){
        guard let p=active,let c=fff3 else {status="FFF3 недоступна.";return}
        guard c.properties.contains(.read) else {status="FFF3 не поддерживает READ.";return}
        log("Запрос безопасного чтения FFF3."); p.readValue(for:c)
    }
    func requestSessionID(){
        guard notificationsOn else {status="Сначала дождись подписки FFF2.";return}
        status="Session ID: пакет WisHome пока не переносился в iOS — безопасная диагностика BLE готова."
        log(status)
        // Intentionally not transmitting a guessed or partially ported protocol packet.
    }
    func disconnect(){ if let p=active { central.cancelPeripheralConnection(p) }; active=nil; connected=false; notificationsOn=false }
}
