/* SPDX-License-Identifier: Apache-2.0 */
/* Private service for the installed Linux comparison. GDBus owns both
 * connections. Only the production SDK uses libdbus or speaks the Port
 * protocol. Observations and fault stimuli use a separate Unix socket. */
#include <gio/gio.h>
#include <glib/gstdio.h>

#include "json.hpp"

#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <set>
#include <string>


namespace {
using Json = nlohmann::json;

constexpr auto kBus = "org.freedesktop.DBus";
constexpr auto kManager = "org.freedesktop.DBus.ObjectManager";
constexpr auto kProperties = "org.freedesktop.DBus.Properties";
constexpr auto kDevice = "org.bluez.Device1";
constexpr auto kGatt = "org.bluez.GattCharacteristic1";
constexpr auto kDevicePath = "/org/bluez/hci0/dev_02_00_00_00_00_01";
constexpr auto kDataPath = "/org/bluez/hci0/dev_02_00_00_00_00_01/service0010/char0011";
constexpr auto kControl = "/run/b06/control";

constexpr auto kXml = R"XML(
<node>
 <interface name="org.freedesktop.DBus.ObjectManager">
  <method name="GetManagedObjects"><arg type="a{oa{sa{sv}}}" direction="out"/></method>
 </interface>
 <interface name="org.freedesktop.DBus.Properties">
  <method name="GetAll"><arg type="s" direction="in"/><arg type="a{sv}" direction="out"/></method>
 </interface>
 <interface name="org.bluez.Device1">
  <method name="Connect"/>
  <method name="Disconnect"/>
  <method name="Pair"/>
 </interface>
 <interface name="org.bluez.GattCharacteristic1">
  <method name="ReadValue">
   <arg type="a{sv}" direction="in"/><arg type="ay" direction="out"/>
  </method>
  <method name="WriteValue"><arg type="ay" direction="in"/><arg type="a{sv}" direction="in"/></method>
  <method name="StartNotify"/>
  <method name="StopNotify"/>
 </interface>
</node>)XML";

void require(bool ok) {
  if (!ok) {
    std::cerr << "unexpected private service observation\n";
    std::abort();
  }
}

GVariant *device() {
  return g_variant_new_parsed(
      "{'Adapter': <objectpath '/org/bluez/hci0'>, 'Address': <'02:00:00:00:00:01'>, "
      "'AddressType': <'public'>, 'Connected': <true>, 'ServicesResolved': <true>}");
}

GVariant *objects() {
  return g_variant_new_parsed(
      "({objectpath '/org/bluez/hci0': {'org.bluez.Adapter1': @a{sv} {}}, "
      "objectpath '/org/bluez/hci0/dev_02_00_00_00_00_01': {'org.bluez.Device1': %@a{sv}}, "
      "objectpath '/org/bluez/hci0/dev_02_00_00_00_00_01/service0010': "
      "{'org.bluez.GattService1': {'Device': <objectpath '/org/bluez/hci0/dev_02_00_00_00_00_01'>, "
      "'UUID': <'180F'>}}, "
      "objectpath '/org/bluez/hci0/dev_02_00_00_00_00_01/service0010/char0011': "
      "{'org.bluez.GattCharacteristic1': {"
      "'Service': <objectpath '/org/bluez/hci0/dev_02_00_00_00_00_01/service0010'>, "
      "'UUID': <'2A19'>, 'Handle': <uint16 17>, 'MTU': <uint16 23>, "
      "'Flags': <['read', 'write', 'write-without-response', 'notify']>}}},)",
      device());
}

class Service {
  GMainLoop *loop_ = g_main_loop_new(nullptr, FALSE);
  GDBusNodeInfo *info_ = g_dbus_node_info_new_for_xml(kXml, nullptr);
  GDBusConnection *allowed_ = nullptr;
  GDBusConnection *denied_ = nullptr;
  GDBusMethodInvocation *held_ = nullptr;
  GDBusMethodInvocation *read_ = nullptr;

  std::set<std::string> senders_;
  std::set<std::string> subscriptions_;
  Json events_ = Json::array();
  std::uint8_t value_ = 42;
  bool hold_ = false;
  bool pause_read_ = false;

  void event(const std::string &sender, const std::string &operation) {
    require(events_.size() < 256 && sender.size() <= 64);
    events_.push_back({{"sender", sender}, {"method", operation}, {"value", value_}});
  }

  static void changed(GDBusConnection *bus, const gchar *, const gchar *, const gchar *,
                      const gchar *, GVariant *parameters, gpointer context) {
    auto &service = *static_cast<Service *>(context);
    if (bus != service.allowed_) return;
    const char *name = nullptr, *prior = nullptr, *current = nullptr;
    g_variant_get(parameters, "(&s&s&s)", &name, &prior, &current);
    if (*current == '\0' && name[0] == ':' && service.senders_.erase(name) == 1) {
      service.subscriptions_.erase(name);
      service.event(name, "Gone");
    }
  }

  static void dispatch(GDBusConnection *bus, const gchar *sender, const gchar *, const gchar *,
                       const gchar *method, GVariant *args, GDBusMethodInvocation *invocation,
                       gpointer context) {
    auto &service = *static_cast<Service *>(context);
    // The policy on the second bus must intercept discovery before this callback.
    require(bus == service.allowed_ && sender != nullptr && sender[0] == ':');
    service.call(sender, method, args, invocation);
  }

  void call(const std::string &sender, const std::string &method, GVariant *args,
            GDBusMethodInvocation *invocation) {
    senders_.insert(sender);
    require(senders_.size() <= 2);
    if (method == "WriteValue") {
      GVariant *bytes = nullptr, *options = nullptr;
      g_variant_get(args, "(@ay@a{sv})", &bytes, &options);
      const char *type = nullptr;
      guint16 offset = 1;
      require(g_variant_n_children(bytes) == 1 && g_variant_n_children(options) == 2 &&
              g_variant_lookup(options, "type", "&s", &type) &&
              g_variant_lookup(options, "offset", "q", &offset) && offset == 0 &&
              (std::strcmp(type, "request") == 0 || std::strcmp(type, "command") == 0));
      g_variant_get_child(bytes, 0, "y", &value_);
      event(sender, type);
      g_variant_unref(bytes);
      g_variant_unref(options);
      if (hold_) {
        require(held_ == nullptr);
        hold_ = false;
        held_ = invocation;
        return;
      }
    } else {
      event(sender, method);
      if (method == "GetManagedObjects") {
        g_dbus_method_invocation_return_value(invocation, objects());
        return;
      }
      if (method == "GetAll") {
        const char *name = nullptr;
        g_variant_get(args, "(&s)", &name);
        require(std::strcmp(name, kDevice) == 0);
        g_dbus_method_invocation_return_value(invocation, g_variant_new("(@a{sv})", device()));
        return;
      }
      if (method == "ReadValue") {
        GVariant *options = g_variant_get_child_value(args, 0);
        require(g_variant_n_children(options) == 0);
        g_variant_unref(options);
        if (pause_read_) {
          require(read_ == nullptr && held_ != nullptr);
          pause_read_ = false;
          read_ = invocation;
          return;
        }
        g_dbus_method_invocation_return_value(invocation, g_variant_new_parsed("([%y],)", value_));
        return;
      }
      if (method == "StartNotify") {
        require(subscriptions_.insert(sender).second);
      } else {
        require(method == "StopNotify" && subscriptions_.erase(sender) == 1);
      }
    }
    g_dbus_method_invocation_return_value(invocation, nullptr);
  }

  GDBusConnection *connect(const char *address) {
    // GLib models this bitmask as an enum even though callers combine flags.
    // NOLINTNEXTLINE(clang-analyzer-optin.core.EnumCastOutOfRange)
    auto flags = static_cast<GDBusConnectionFlags>(G_DBUS_CONNECTION_FLAGS_AUTHENTICATION_CLIENT |
                                                   G_DBUS_CONNECTION_FLAGS_MESSAGE_BUS_CONNECTION);
    auto *bus = g_dbus_connection_new_for_address_sync(address, flags, nullptr, nullptr, nullptr);
    require(bus != nullptr);
    static const GDBusInterfaceVTable handlers = {dispatch, nullptr, nullptr, {nullptr}};
    const auto publish = [&](const char *name, const char *path) {
      auto *interface = g_dbus_node_info_lookup_interface(info_, name);
      require(interface != nullptr &&
              g_dbus_connection_register_object(bus, path, interface, &handlers, this, nullptr,
                                                nullptr) > 0);
    };
    publish(kManager, "/");
    publish(kProperties, kDevicePath);
    publish(kDevice, kDevicePath);
    publish(kGatt, kDataPath);
    g_dbus_connection_signal_subscribe(bus, kBus, kBus, "NameOwnerChanged", "/org/freedesktop/DBus",
                                       nullptr, G_DBUS_SIGNAL_FLAGS_NONE, changed, this, nullptr);
    auto *result = g_dbus_connection_call_sync(
        bus, kBus, "/org/freedesktop/DBus", kBus, "RequestName",
        g_variant_new("(su)", "org.bluez", 4U), G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, 2000,
        nullptr, nullptr);
    require(result != nullptr);
    guint32 outcome = 0;
    g_variant_get(result, "(u)", &outcome);
    g_variant_unref(result);
    require(outcome == 1);
    return bus;
  }

  std::string command(char code) {
    switch (code) {
    case 'S':
      break;
    case 'H':
      require(!held_ && !hold_);
      hold_ = true;
      break;
    case 'P':
      require(held_ && !pause_read_ && !read_);
      pause_read_ = true;
      break;
    case 'C':
      require(!held_ && read_);
      g_dbus_method_invocation_return_value(read_, g_variant_new_parsed("([%y],)", value_));
      read_ = nullptr;
      require(g_dbus_connection_flush_sync(allowed_, nullptr, nullptr));
      break;
    case 'R':
      require(held_ != nullptr && read_ != nullptr);
      g_dbus_method_invocation_return_value(held_, nullptr);
      held_ = nullptr;
      require(g_dbus_connection_flush_sync(allowed_, nullptr, nullptr));
      break;
    case 'N': {
      require(!subscriptions_.empty());
      auto *signal = g_variant_new_parsed(
          "('org.bluez.GattCharacteristic1', {'Value': <[%y]>}, @as [])", value_);
      require(g_dbus_connection_emit_signal(allowed_, nullptr, kDataPath, kProperties,
                                            "PropertiesChanged", signal, nullptr));
      require(g_dbus_connection_flush_sync(allowed_, nullptr, nullptr));
      break;
    }
    case 'Q':
      require(!held_ && !hold_ && !pause_read_ && !read_ && senders_.empty() &&
              subscriptions_.empty());
      g_main_loop_quit(loop_);
      break;
    default:
      require(false);
    }
    const Json observation = {{"senders", senders_},         {"subscriptions", subscriptions_},
                              {"events", events_},           {"pending", held_ != nullptr},
                              {"reading", read_ != nullptr}, {"value", value_}};
    return observation.dump() + "\n";
  }

  static gboolean control(GSocketService *, GSocketConnection *connection, GObject *,
                          gpointer context) {
    auto &service = *static_cast<Service *>(context);
    g_socket_set_timeout(g_socket_connection_get_socket(connection), 2);
    // NOLINTNEXTLINE(bugprone-casting-through-void): GLib checks the stream type inside this macro.
    auto *stream = G_IO_STREAM(connection);
    char request = 0;
    require(g_input_stream_read(g_io_stream_get_input_stream(stream), &request, 1, nullptr,
                                nullptr) == 1);
    const auto response = service.command(request);
    require(response.size() <= 32768);
    gsize sent = 0;
    require(g_output_stream_write_all(g_io_stream_get_output_stream(stream), response.data(),
                                      response.size(), &sent, nullptr, nullptr) &&
            sent == response.size());
    require(g_io_stream_close(stream, nullptr, nullptr));
    return TRUE;
  }

 public:
  void run() {
    require(info_ != nullptr);
    allowed_ = connect("unix:path=/run/b06/allowed");
    denied_ = connect("unix:path=/run/b06/denied");
    GSocketService *service = g_socket_service_new();
    GSocketAddress *address = g_unix_socket_address_new(kControl);
    // NOLINTNEXTLINE(bugprone-casting-through-void): retain the checked GObject listener cast.
    auto *listener = G_SOCKET_LISTENER(service);
    require(g_socket_listener_add_address(listener, address, G_SOCKET_TYPE_STREAM,
                                          G_SOCKET_PROTOCOL_DEFAULT, nullptr, nullptr, nullptr));
    g_object_unref(address);
    g_signal_connect(service, "incoming", G_CALLBACK(control), this);
    g_socket_service_start(service);
    g_main_loop_run(loop_);
    g_socket_service_stop(service);
    g_socket_listener_close(listener);
    g_object_unref(service);
    require(g_unlink(kControl) == 0);
    for (auto *bus : {allowed_, denied_}) {
      require(g_dbus_connection_close_sync(bus, nullptr, nullptr));
      g_object_unref(bus);
    }
    g_dbus_node_info_unref(info_);
    g_main_loop_unref(loop_);
  }
};
} // namespace

int main() {
  Service service;
  service.run();
}
