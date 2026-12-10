#ifndef SERIALIZERS_TELEMETRY_CONFIG_H
#define SERIALIZERS_TELEMETRY_CONFIG_H

#include "telemetry_config.pb.h"

#include <cstdint>
#include <optional>
#include <string>
#include <vector>
#include <unordered_map>

namespace Serializers
{
namespace Configs
{
struct CanDevice
{
    std::string socket{};
    std::string name{};
    float bitrate{};
    std::vector<std::string> networks;
    
    CanDevice() = default;
    CanDevice(const PbConfigs::CanDevice& protobuf);
    operator PbConfigs::CanDevice() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct GpsDevice
{
    std::string address{};
    std::string mode{};
    int32_t tcpPort{};
    bool enabled{};
    std::optional<int32_t> speed;
    std::optional<int32_t> port;
    
    GpsDevice() = default;
    GpsDevice(const PbConfigs::GpsDevice& protobuf);
    operator PbConfigs::GpsDevice() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct Devices
{
    std::vector<CanDevice> can;
    std::vector<GpsDevice> gps;
    
    Devices() = default;
    Devices(const PbConfigs::Devices& protobuf);
    operator PbConfigs::Devices() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct Connection
{
    std::string ip{};
    std::string port{};
    std::string mode{};
    std::string whoamiUrl{};
    bool tlsEnabled{};
    std::string cafile{};
    std::string capath{};
    std::string certfile{};
    std::string keyfile{};
    
    Connection() = default;
    Connection(const PbConfigs::Connection& protobuf);
    operator PbConfigs::Connection() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct ConnectionSettings
{
    bool enabled{};
    bool downsampleEnabled{};
    bool downsampleSkipData{};
    int64_t downsampleMps{};
    int64_t sendRate{};
    bool sendSensorData{};
    
    ConnectionSettings() = default;
    ConnectionSettings(const PbConfigs::ConnectionSettings& protobuf);
    operator PbConfigs::ConnectionSettings() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct ConnectionPair
{
    Connection config{};
    ConnectionSettings settings{};
    
    ConnectionPair() = default;
    ConnectionPair(const PbConfigs::ConnectionPair& protobuf);
    operator PbConfigs::ConnectionPair() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct ConnectionRepeated
{
    std::vector<ConnectionPair> pairs;
    
    ConnectionRepeated() = default;
    ConnectionRepeated(const PbConfigs::ConnectionRepeated& protobuf);
    operator PbConfigs::ConnectionRepeated() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct TpmsSensorIds
{
    uint32_t fl{};
    uint32_t fr{};
    uint32_t rl{};
    uint32_t rr{};
    
    TpmsSensorIds() = default;
    TpmsSensorIds(const PbConfigs::TpmsSensorIds& protobuf);
    operator PbConfigs::TpmsSensorIds() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct TpmsSensors
{
    bool enabled{};
    std::string rtl433Path{};
    bool recordSignals{};
    TpmsSensorIds sensorIds{};
    
    TpmsSensors() = default;
    TpmsSensors(const PbConfigs::TpmsSensors& protobuf);
    operator PbConfigs::TpmsSensors() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};

struct TelemetryConfig
{
    std::string vehicleId{};
    std::string deviceId{};
    uint64_t role{};
    std::string connName{};
    std::string devName{};
    bool cameraEnabled{};
    bool generateCsv{};
    bool waitForReady{};
    std::unordered_map<std::string, ConnectionRepeated> connections;
    std::unordered_map<std::string, Devices> devices;
    TpmsSensors tpmsSensors{};
    
    TelemetryConfig() = default;
    TelemetryConfig(const PbConfigs::TelemetryConfig& protobuf);
    operator PbConfigs::TelemetryConfig() const;

    std::string serializeAsJsonString() const;
    std::string serializeAsProtobufString() const;
    bool deserializeFromJsonString(const std::string& str);
    bool deserializeFromProtobufString(const std::string& str);
};
}
}

#endif