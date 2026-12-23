import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'
import SelectField from '../SelectField'

const select = () => screen.getByRole('combobox', { name: 'Country' })
const options = (
  <>
    <option value="">Choose...</option>
    <option value="ca">Canada</option>
  </>
)

describe('SelectField', () => {
  it('labels a list of its options and passes its attributes through', () => {
    render(<SelectField id="country" label="Country" autoComplete="country" defaultValue="ca">{options}</SelectField>)

    expect(select()).toHaveDisplayValue('Canada')
    expect(screen.getAllByRole('option').map(option => option.textContent)).toEqual(['Choose...', 'Canada'])
    expect(select()).toHaveAttribute('name', 'country')
    expect(select()).toHaveAttribute('autocomplete', 'country')
    expect(select()).toHaveAttribute('aria-invalid', 'false')
    expect(select()).not.toHaveAttribute('aria-describedby')
  })

  it('takes a name apart from its id', () => {
    render(<SelectField id="edit-7" name="country" label="Country">{options}</SelectField>)

    expect(select()).toHaveAttribute('id', 'edit-7')
    expect(select()).toHaveAttribute('name', 'country')
  })

  it('marks the field invalid and reads the message before the hint', () => {
    render(<SelectField id="country" label="Country" hint="Where you live." error="Required">{options}</SelectField>)

    expect(select()).toHaveAttribute('aria-invalid', 'true')
    expect(select()).toHaveAccessibleDescription('Required Where you live.')
  })
})
