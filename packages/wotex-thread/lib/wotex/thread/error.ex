defmodule Wotex.Thread.Error do
  @moduledoc """
  An error from this package.

  | Field | Meaning |
  | --- | --- |
  | `code` | What went wrong |
  | `field` | Which input was wrong, if known |
  | `class` | The kind of error, for `Wotex.Runtime` |
  | `effect` | `:unknown` if a change may have worked, otherwise `:none` |

  With `effect: :unknown`, check the state of the network before you try again. `retryable` is then always
  false.

  An error has no keys and no text from the node. If you create one with `new/3`, keep it that way.
  """

  @enforce_keys [:code]
  defstruct [:code, :field, :class, details: %{}, retryable: false, effect: :none]

  @typedoc "An error. The effect `:unknown` means that a change may have reached the network."
  @type t :: %__MODULE__{
          code: atom(),
          field: atom() | nil,
          class: :timeout | :unavailable | :rate_limited | :protocol | :permanent | nil,
          details: map(),
          retryable: boolean(),
          effect: :none | :unknown
        }

  @doc "Builds a failure from library-owned codes and non-secret details."
  @spec new(atom(), atom() | nil, map()) :: t()
  def new(code, field \\ nil, details \\ %{}),
    do: %__MODULE__{code: code, field: field, details: details, class: classify_code(code)}

  @doc false
  @spec unknown_effect(t()) :: t()
  def unknown_effect(%__MODULE__{} = error),
    do: %{error | effect: :unknown, class: :permanent, retryable: false}

  @doc false
  @spec classify(t()) :: t()
  def classify(%__MODULE__{effect: :unknown} = error), do: unknown_effect(error)

  def classify(%__MODULE__{} = error),
    do: %{error | class: classify_code(error.code), retryable: false}

  defp classify_code(code)
       when code in [
              :timeout,
              :deadline_exceeded,
              :cleanup_timeout,
              :formation_timeout,
              :management_timeout,
              :commissioner_timeout,
              :joiner_timeout
            ],
       do: :timeout

  defp classify_code(code)
       when code in [
              :connection_failed,
              :connect_failed,
              :connection_closed,
              :transport_closed,
              :transport_error,
              :transport_exception,
              :transport_exit,
              :transport_throw,
              :transport_unavailable,
              :storage_unavailable
            ],
       do: :unavailable

  defp classify_code(code) when code in [:busy, :receiver_overflow], do: :rate_limited

  defp classify_code(code)
       when code in [
              :invalid_response,
              :remote_error,
              :response_mismatch,
              :invalid_transport_return,
              :response_limit
            ],
       do: :protocol

  defp classify_code(code)
       when code in [
              :cancelled,
              :commissioner_rejected,
              :creation_not_allowed,
              :dataset_exists,
              :dataset_not_found,
              :dataset_required,
              :duplicate_tlv,
              :invalid_callback,
              :invalid_dataset,
              :invalid_dataset_kind,
              :invalid_form,
              :invalid_form_address,
              :invalid_handle,
              :incompatible_backend,
              :invalid_joiner_admission,
              :invalid_joiner_config,
              :invalid_joiner_identity,
              :invalid_message,
              :invalid_options,
              :invalid_request,
              :invalid_session,
              :invalid_state,
              :invalid_subscription,
              :invalid_timeout,
              :invalid_tlv,
              :invalid_transport_context,
              :invalid_value,
              :not_owned,
              :not_supported,
              :owner_down,
              :probe_required,
              :subscription_not_found,
              :target_mismatch,
              :transport_required,
              :truncated_dataset,
              :unsupported_content_type,
              :unsupported_operation,
              :unsupported_profile,
              :unsupported_security,
              :wrong_owner,
              :already_open,
              :interface_in_use
            ],
       do: :permanent

  defp classify_code(_), do: nil
end
