import { useState, type ChangeEvent } from 'react'
import { flushSync } from 'react-dom'

// A message for each field that has one, keyed by field id
type FieldErrors<V> = Partial<Record<keyof V, string | undefined>>

// Each field's value: its text, or whether a checkbox is ticked. Written
// out, so { acceptTerms: false } holds a boolean, not the literal false.
type FieldValues<V> = { [K in keyof V]: V[K] extends boolean ? boolean : string }

// The fields components/forms/ renders
type FieldElement = HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement

// Values and validation messages for a form of FormFields, TextAreaFields
// and SelectFields, keyed by field id
export function useFormFields<V extends Record<string, string | boolean>>(startingValues: V) {
  // V's own types are no wider than its fields'
  const initialValues = startingValues as FieldValues<V>
  const [values, setValues] = useState(initialValues)
  const [errors, setErrors] = useState<FieldErrors<V>>({})

  // Editing a field clears its message. A checkbox's value is whether it is
  // ticked.
  const handleChange = (e: ChangeEvent<FieldElement>) => {
    const field = e.target
    const { name } = field
    const value = field instanceof HTMLInputElement && field.type === 'checkbox' ? field.checked : field.value
    setValues(prev => ({ ...prev, [name]: value }))
    setErrors(prev => ({ ...prev, [name]: undefined }))
  }

  // Returns whether every field is valid. If not, shows the messages and
  // focuses the first invalid field, so a screen reader reads its message.
  const validate = (form: HTMLFormElement, fieldErrors: FieldErrors<V>) => {
    const firstInvalid = Object.keys(fieldErrors).find(name => fieldErrors[name])
    // Rendered before focusing, so the message is there to be read
    flushSync(() => setErrors(fieldErrors))
    if (!firstInvalid) return true
    // Every field is one of components/forms/, whose id names its control
    const field = form.elements.namedItem(firstInvalid) as FieldElement
    field.focus()
    return false
  }

  // Back to the starting values (or new ones), with no messages
  const reset = (nextValues: FieldValues<V> = initialValues) => {
    setValues(nextValues)
    setErrors({})
  }

  return { values, errors, handleChange, validate, reset }
}
