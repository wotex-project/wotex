defmodule Wotex.OPCUA.Error do
  @moduledoc """
  An error of this package.

  | Field | Meaning |
  | --- | --- |
  | `code` | What went wrong. Use this in your code |
  | `field` | Which input was wrong, if any |
  | `details` | More information |
  | `retryable` | Whether trying again can help |
  | `effect` | `:none`, or `:unknown` if a write or call may have reached the server |
  | `class` | The kind of error, for `Wotex.Runtime` |

  `classify/1` fills in the class:

  | Class | Cause |
  | --- | --- |
  | `:timeout` | Too late |
  | `:unavailable` | The connection or the program is gone |
  | `:rate_limited` | Too many requests |
  | `:protocol` | A wrong answer |
  | `:permanent` | Wrong input, security, not supported, or an unknown effect |

  Only the first three can be tried again, and only without an effect. `new/3` keeps the details as you give them, so never put
  a password or value in them.
  """

  @enforce_keys [:code]
  defstruct [:code, :field, :class, details: %{}, retryable: false, effect: :none]

  @typedoc "Runtime failure class, or nil when a failure is unclassified."
  @type class :: :timeout | :unavailable | :rate_limited | :protocol | :permanent | nil

  @typedoc "A bounded failure; `:unknown` effect means a write may have reached its peer."
  @type t :: %__MODULE__{
          code: atom(),
          field: atom() | nil,
          class: class(),
          details: map(),
          retryable: boolean(),
          effect: :none | :unknown
        }

  @classes %{
    timeout: [:deadline_exceeded],
    unavailable: [
      :connection_failed,
      :native_process_terminated,
      :native_startup_failed,
      :native_owner_lost,
      :transport_error,
      :transport_exit
    ],
    rate_limited: [:busy],
    protocol: [
      :response_mismatch,
      :invalid_native_frame,
      :invalid_response,
      :invalid_result,
      :invalid_transport_return,
      :response_limit,
      :sequence_gap,
      :unsupported_remote_reference,
      :invalid_bytestring
    ],
    permanent: [
      :target_mismatch,
      :invalid_form,
      :invalid_form_address,
      :invalid_node_id,
      :invalid_value,
      :invalid_arguments,
      :invalid_message,
      :invalid_options,
      :invalid_native_configuration,
      :invalid_timeout,
      :invalid_transport_context,
      :transport_required,
      :variant_type_required,
      :unsupported_operation,
      :unsupported_type,
      :unsupported_protocol,
      :unsupported_content_type,
      :unsupported_profile,
      :persistent_session_required,
      :not_supported,
      :authentication_failed,
      :certificate_invalid
    ]
  }

  @doc "Builds a failure from library-owned codes and non-secret details."
  @spec new(atom(), atom() | nil, map()) :: t()
  def new(code, field \\ nil, details \\ %{}),
    do: %__MODULE__{code: code, field: field, details: details}

  @doc "Sets the Runtime class and retry hint from the code and effect."
  @spec classify(t()) :: t()
  def classify(%__MODULE__{effect: :unknown} = error),
    do: %{error | class: :permanent, retryable: false}

  def classify(%__MODULE__{code: code} = error) do
    class = Enum.find_value(@classes, fn {class, codes} -> if code in codes, do: class end)
    %{error | class: class, retryable: class in [:timeout, :unavailable, :rate_limited]}
  end
end
