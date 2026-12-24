import type { ComponentProps, ReactNode } from 'react'
import FieldLayout, { type FieldProps } from './FieldLayout'

type FormFieldProps = Omit<ComponentProps<'input'>, 'children'> & FieldProps & {
  children?: ReactNode
}

// A labelled input with an optional hint and its validation message
// (FieldLayout). Children (such as a form's buttons) sit on the input's
// line. The name defaults to the id, which must be unique on the page; pass
// a name when several forms hold the same field. A checkbox comes before
// its label, on one line, and takes no children.
export default function FormField({ id, name = id, label, error, hint, children, ...inputProps }: FormFieldProps) {
  const checkbox = inputProps.type === 'checkbox'

  return (
    <FieldLayout id={id} label={label} error={error} hint={hint} inline={checkbox}>
      {aria => {
        const input = (
          <input
            id={id}
            name={name}
            className={checkbox ? 'form-checkbox' : 'form-input'}
            {...aria}
            {...inputProps}
          />
        )
        return children && !checkbox ? <div className="form-row">{input}{children}</div> : input
      }}
    </FieldLayout>
  )
}
