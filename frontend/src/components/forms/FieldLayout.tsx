import type { ReactNode } from 'react'

// What every form field takes besides its control's own attributes
export interface FieldProps {
  id: string
  label: ReactNode
  error?: string | undefined
  hint?: string | undefined
}

interface FieldLayoutProps extends FieldProps {
  // The control goes before its label, on one line
  inline?: boolean
  // Renders the control, which must take these attributes
  children: (aria: { 'aria-invalid': boolean; 'aria-describedby': string | undefined }) => ReactNode
}

// What FormField, TextAreaField and SelectField share: the label, the hint
// and the validation message round a control. The message marks the control
// invalid, and screen readers read it, then the hint, along with the label.
export default function FieldLayout({ id, label, error, hint, inline = false, children }: FieldLayoutProps) {
  const errorId = error ? `${id}-error` : undefined
  const hintId = hint ? `${id}-hint` : undefined
  const control = children({
    'aria-invalid': !!error,
    'aria-describedby': [errorId, hintId].filter(Boolean).join(' ') || undefined,
  })
  const labelElement = <label htmlFor={id} className="form-label">{label}</label>

  return (
    <div className="form-group">
      {inline
        ? <div className="form-check">{control}{labelElement}</div>
        : <>{labelElement}{control}</>}
      {hint && <p id={hintId} className="form-hint">{hint}</p>}
      {error && <p id={errorId} className="field-error">{error}</p>}
    </div>
  )
}
