type Props = { messages: string[] }

export function FormErrors({ messages }: Props) {
  if (messages.length === 0) return null
  return (
    <div className="error" role="alert">
      {messages.map((message) => (
        <div key={message}>{message}</div>
      ))}
    </div>
  )
}
