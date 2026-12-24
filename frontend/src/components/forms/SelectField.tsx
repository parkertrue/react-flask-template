import type { ComponentProps, ReactNode } from 'react'
import FieldLayout, { type FieldProps } from './FieldLayout'

type SelectFieldProps = Omit<ComponentProps<'select'>, 'multiple'> & FieldProps & {
  children: ReactNode
}

// FormField for one choice from a list: a labelled select with an optional
// hint and its validation message. Its children are the <option>s; start
// with an empty-valued one ("Choose...") when nothing is chosen for the
// user. A select ignores readOnly: while busy, mark it aria-readonly and
// guard its change handler, as with a checkbox.
export default function SelectField({ id, name = id, label, error, hint, children, ...selectProps }: SelectFieldProps) {
  return (
    <FieldLayout id={id} label={label} error={error} hint={hint}>
      {aria => (
        <select id={id} name={name} className="form-input form-select" {...aria} {...selectProps}>
          {children}
        </select>
      )}
    </FieldLayout>
  )
}
