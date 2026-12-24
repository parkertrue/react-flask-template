import type { ComponentProps } from 'react'
import FieldLayout, { type FieldProps } from './FieldLayout'

type TextAreaFieldProps = Omit<ComponentProps<'textarea'>, 'children'> & FieldProps

// FormField for text of several lines: a labelled textarea with an optional
// hint and its validation message. rows sets its starting height, and the
// user can drag it taller.
export default function TextAreaField({ id, name = id, label, error, hint, ...textAreaProps }: TextAreaFieldProps) {
  return (
    <FieldLayout id={id} label={label} error={error} hint={hint}>
      {aria => <textarea id={id} name={name} className="form-input form-textarea" {...aria} {...textAreaProps} />}
    </FieldLayout>
  )
}
